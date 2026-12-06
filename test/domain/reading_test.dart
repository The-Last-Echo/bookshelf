import 'package:bookshelf/domain/models/reading.dart';
import 'package:bookshelf/domain/models/reading_with_progress.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calculateProgressPercent', () {
    test('calculates a percentage and caps it at 100', () {
      expect(calculateProgressPercent(currentPage: 25, pageCount: 100), 25);
      expect(calculateProgressPercent(currentPage: 120, pageCount: 100), 100);
      expect(calculateProgressPercent(currentPage: 0, pageCount: 100), 0);
    });

    test('returns null when the page count or progress is unknown', () {
      expect(
        calculateProgressPercent(currentPage: 20, pageCount: null),
        isNull,
      );
      expect(
        calculateProgressPercent(currentPage: null, pageCount: 100),
        isNull,
      );
      expect(calculateProgressPercent(currentPage: 20, pageCount: 0), isNull);
    });
  });

  group('displayedRatingForWork', () {
    test(
      'uses the latest finished rated reading and ignores other readings',
      () {
        final readings = [
          _reading(
            id: 'older',
            finishedOn: PartialDate(year: 2026, month: 1, day: 10),
            rating: 7,
          ),
          _reading(
            id: 'newer',
            finishedOn: PartialDate(year: 2026, month: 2, day: 10),
            rating: 9,
          ),
          _reading(
            id: 'abandoned',
            status: ReadingStatus.abandoned,
            finishedOn: PartialDate(year: 2026, month: 3, day: 10),
            rating: 10,
          ),
          _reading(
            id: 'unrated',
            finishedOn: PartialDate(year: 2026, month: 4, day: 10),
            rating: null,
          ),
        ];

        expect(displayedRatingForWork(readings), 9);
      },
    );

    test(
      'uses start date and then creation time to break finish-date ties',
      () {
        final readings = [
          _reading(
            id: 'earlier-start',
            startedOn: DateTime.utc(2026, 1, 1),
            finishedOn: PartialDate(year: 2026, month: 2, day: 1),
            createdAt: DateTime.utc(2026, 1, 1),
            rating: 4,
          ),
          _reading(
            id: 'later-start',
            startedOn: DateTime.utc(2026, 1, 2),
            finishedOn: PartialDate(year: 2026, month: 2, day: 1),
            createdAt: DateTime.utc(2026, 1, 1),
            rating: 6,
          ),
          _reading(
            id: 'later-created',
            startedOn: DateTime.utc(2026, 1, 2),
            finishedOn: PartialDate(year: 2026, month: 2, day: 1),
            createdAt: DateTime.utc(2026, 1, 2),
            rating: 8,
          ),
        ];

        expect(displayedRatingForWork(readings), 8);
      },
    );

    test('returns null when there is no eligible reading', () {
      expect(displayedRatingForWork([]), isNull);
      expect(
        displayedRatingForWork([
          _reading(
            id: 'deleted',
            finishedOn: PartialDate(year: 2026, month: 1, day: 1),
            rating: 5,
            deletedAt: DateTime.utc(2026, 2, 1),
          ),
        ]),
        isNull,
      );
    });

    test('known partial finish dates outrank unknown dates', () {
      final readings = [
        _reading(
          id: 'known-month',
          finishedOn: PartialDate(year: 2026, month: 5),
          rating: 6,
        ),
        _reading(
          id: 'unknown-finish-later-start',
          startedOn: DateTime.utc(2026, 6, 19),
          finishedOn: null,
          rating: 9,
        ),
        _reading(
          id: 'known-year',
          finishedOn: PartialDate(year: 2026),
          rating: 8,
        ),
      ];

      expect(displayedRatingForWork(readings), 6);
    });

    test('unknown finish dates fall back to start and creation dates', () {
      final readings = [
        _reading(
          id: 'older-start',
          startedOn: DateTime.utc(2026, 1, 1),
          finishedOn: null,
          createdAt: DateTime.utc(2026, 5, 1),
          rating: 4,
        ),
        _reading(
          id: 'newer-start',
          startedOn: DateTime.utc(2026, 2, 1),
          finishedOn: null,
          createdAt: DateTime.utc(2026, 1, 1),
          rating: 7,
        ),
        _reading(
          id: 'without-dates',
          startedOn: null,
          finishedOn: null,
          createdAt: DateTime.utc(2026, 6, 1),
          rating: 9,
        ),
      ];

      expect(displayedRatingForWork(readings), 7);
    });
  });

  group('compareReadingsNewestFirst', () {
    test(
      'uses the start date or partial finish date and puts no dates last',
      () {
        final noDates = _reading(
          id: 'no-dates',
          startedOn: null,
          finishedOn: null,
          rating: null,
        );
        final olderFinish = _reading(
          id: 'older-finish',
          startedOn: null,
          finishedOn: PartialDate(year: 2025),
          rating: null,
        );
        final newerStart = _reading(
          id: 'newer-start',
          startedOn: DateTime.utc(2026, 6, 1),
          finishedOn: null,
          rating: null,
        );
        final readings = [noDates, olderFinish, newerStart]
          ..sort(compareReadingsNewestFirst);

        expect(readings.map((reading) => reading.id), [
          'newer-start',
          'older-finish',
          'no-dates',
        ]);
      },
    );

    test('breaks date ties by creation time and then id', () {
      final readings = [
        _reading(
          id: 'a',
          startedOn: DateTime.utc(2026, 1, 1),
          finishedOn: null,
          createdAt: DateTime.utc(2026, 1, 2),
          rating: null,
        ),
        _reading(
          id: 'z',
          startedOn: DateTime.utc(2026, 1, 1),
          finishedOn: null,
          createdAt: DateTime.utc(2026, 1, 2),
          rating: null,
        ),
        _reading(
          id: 'newer-created',
          startedOn: DateTime.utc(2026, 1, 1),
          finishedOn: null,
          createdAt: DateTime.utc(2026, 1, 3),
          rating: null,
        ),
      ];
      readings.sort(compareReadingsNewestFirst);

      expect(readings.map((reading) => reading.id), [
        'newer-created',
        'z',
        'a',
      ]);
    });
  });
}

Reading _reading({
  required String id,
  ReadingStatus status = ReadingStatus.finished,
  DateTime? startedOn,
  required PartialDate? finishedOn,
  DateTime? createdAt,
  required int? rating,
  DateTime? deletedAt,
}) {
  return Reading(
    id: id,
    workId: 'work',
    copyId: null,
    startedOn: startedOn,
    finishedOn: finishedOn,
    status: status,
    ratingHalfStars: rating,
    createdAt: createdAt ?? DateTime.utc(2026, 1, 1),
    updatedAt: createdAt ?? DateTime.utc(2026, 1, 1),
    deletedAt: deletedAt,
  );
}
