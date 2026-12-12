import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/library_statistics.dart';
import 'package:bookshelf/domain/models/loan.dart';
import 'package:bookshelf/domain/models/reading.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  StatisticsReading entry(
    String id, {
    ReadingStatus status = ReadingStatus.finished,
    int? year = 2026,
    int? rating,
    int? pageCount,
    DateTime? deletedAt,
  }) {
    final date = DateTime.utc(2025, 1, 1);
    return StatisticsReading(
      reading: Reading(
        id: id,
        workId: 'work-$id',
        copyId: null,
        startedOn: date,
        finishedOn: year == null ? null : PartialDate(year: year),
        status: status,
        ratingHalfStars: rating,
        createdAt: date,
        updatedAt: date,
        deletedAt: deletedAt,
      ),
      pageCount: pageCount,
    );
  }

  StatisticsWork work(
    String id, {
    List<String> genres = const [],
    List<StatisticsReading> readings = const [],
  }) => StatisticsWork(id: id, genreNames: genres, readings: readings);

  LibraryStatistics calculate({
    List<StatisticsWork> works = const [],
    List<Loan> loans = const [],
    DateTime? today,
  }) => calculateLibraryStatistics(
    StatisticsSnapshot(works: works, activeLoans: loans),
    today: today ?? DateTime(2026, 6, 20, 15),
  );

  test('empty library has no works or chart data', () {
    final result = calculate();

    expect(result.isEmpty, isTrue);
    expect(result.totalWorks, 0);
    expect(result.statusCounts.every((item) => item.count == 0), isTrue);
    expect(result.finishedReadingsByYear, isEmpty);
    expect(result.mostPresentGenres, isEmpty);
    expect(result.averageRatingOutOfFive, isNull);
  });

  test('status distribution uses the library status precedence', () {
    final result = calculate(
      works: [
        work('to-read'),
        work(
          'in-progress',
          readings: [entry('active', status: ReadingStatus.inProgress)],
        ),
        work(
          'read',
          readings: [
            entry('finished'),
            entry('abandoned', status: ReadingStatus.abandoned),
          ],
        ),
        work(
          'abandoned',
          readings: [entry('abandoned-only', status: ReadingStatus.abandoned)],
        ),
        work(
          'deleted-reading',
          readings: [
            entry(
              'removed',
              status: ReadingStatus.inProgress,
              deletedAt: DateTime.utc(2026),
            ),
          ],
        ),
      ],
    );

    expect(
      {for (final item in result.statusCounts) item.status: item.count},
      {
        LibraryStatus.nonLu: 2,
        LibraryStatus.enCours: 1,
        LibraryStatus.lu: 1,
        LibraryStatus.abandonne: 1,
      },
    );
  });

  test(
    'rereading counts each finished reading and sorts years newest first',
    () {
      final result = calculate(
        works: [
          work(
            'reread',
            readings: [
              entry('first', year: 2024),
              entry('second', year: 2026),
              entry('third', year: 2026),
            ],
          ),
        ],
      );

      expect(
        result.finishedReadingsByYear
            .map((item) => (item.year, item.count))
            .toList(),
        [(2026, 2), (2024, 1)],
      );
    },
  );

  test('finished readings with an unknown date have a separate year row', () {
    final result = calculate(
      works: [
        work(
          'dates',
          readings: [entry('known', year: 2024), entry('unknown', year: null)],
        ),
      ],
    );

    expect(
      result.finishedReadingsByYear
          .map((item) => (item.year, item.count))
          .toList(),
      [(2024, 1), (null, 1)],
    );
  });

  test('abandoned readings do not count as finished', () {
    final result = calculate(
      works: [
        work(
          'abandoned',
          readings: [
            entry(
              'abandoned-reading',
              status: ReadingStatus.abandoned,
              pageCount: 400,
            ),
          ],
        ),
      ],
    );

    expect(result.finishedReadingsByYear, isEmpty);
    expect(result.pagesRead, 0);
    expect(result.readingsWithoutPageCount, 0);
  });

  test(
    'average uses each displayed rating, ignores unrated works and rounds',
    () {
      final result = calculate(
        works: [
          work(
            'rated-one',
            readings: [
              entry('old-rating', year: 2024, rating: 10),
              entry('displayed-rating', year: 2026, rating: 5),
            ],
          ),
          work('rated-two', readings: [entry('second-rating', rating: 6)]),
          work('unrated', readings: [entry('no-rating')]),
        ],
      );

      expect(result.ratedWorkCount, 2);
      expect(result.averageRatingOutOfFive, 2.8);
    },
  );

  test('pages sum known finished counts and report missing page counts', () {
    final result = calculate(
      works: [
        work(
          'pages',
          readings: [
            entry('known', pageCount: 321),
            entry('unknown', pageCount: null),
            entry(
              'in-progress',
              status: ReadingStatus.inProgress,
              pageCount: 500,
            ),
          ],
        ),
      ],
    );

    expect(result.pagesRead, 321);
    expect(result.readingsWithoutPageCount, 1);
  });

  test('top five genres sort by count then name', () {
    final result = calculate(
      works: [
        work('one', genres: ['Beta', 'Alpha', 'Delta', 'Epsilon', 'Gamma']),
        work('two', genres: ['Beta', 'Alpha', 'Delta', 'Epsilon', 'Gamma']),
        work('three', genres: ['Beta', 'Alpha']),
        work('four', genres: ['Zeta']),
      ],
    );

    expect(
      result.mostPresentGenres
          .map((item) => (item.name, item.workCount))
          .toList(),
      [('Alpha', 3), ('Beta', 3), ('Delta', 2), ('Epsilon', 2), ('Gamma', 2)],
    );
  });

  test('current loans and overdue status use the injected local date', () {
    final today = DateTime(2026, 6, 20, 23, 45);
    final result = calculate(
      today: today,
      loans: [
        _loan(
          'lent-late',
          LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 19),
        ),
        _loan(
          'lent-today',
          LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 20),
        ),
        _loan(
          'borrowed-late',
          LoanDirection.borrowed,
          dueOn: DateTime.utc(2026, 6, 18),
        ),
        _loan('borrowed-no-due', LoanDirection.borrowed),
        _loan(
          'returned',
          LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 1),
          returnedOn: DateTime.utc(2026, 6, 10),
        ),
      ],
    );

    expect(result.ongoingLentLoans, 2);
    expect(result.ongoingBorrowedLoans, 2);
    expect(result.overdueLoans, 2);
  });
}

Loan _loan(
  String id,
  LoanDirection direction, {
  DateTime? dueOn,
  DateTime? returnedOn,
}) => Loan(
  id: id,
  copyId: 'copy-$id',
  direction: direction,
  personName: 'Personne',
  startedOn: DateTime.utc(2026, 6, 1),
  dueOn: dueOn,
  returnedOn: returnedOn,
  createdAt: DateTime.utc(2026, 6, 1),
);
