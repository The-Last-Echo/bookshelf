import 'package:bookshelf/domain/models/reading.dart';
import 'package:bookshelf/domain/models/reading_with_progress.dart';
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
            finishedOn: DateTime.utc(2026, 1, 10),
            rating: 7,
          ),
          _reading(
            id: 'newer',
            finishedOn: DateTime.utc(2026, 2, 10),
            rating: 9,
          ),
          _reading(
            id: 'abandoned',
            status: ReadingStatus.abandoned,
            finishedOn: DateTime.utc(2026, 3, 10),
            rating: 10,
          ),
          _reading(
            id: 'unrated',
            finishedOn: DateTime.utc(2026, 4, 10),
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
            finishedOn: DateTime.utc(2026, 2, 1),
            createdAt: DateTime.utc(2026, 1, 1),
            rating: 4,
          ),
          _reading(
            id: 'later-start',
            startedOn: DateTime.utc(2026, 1, 2),
            finishedOn: DateTime.utc(2026, 2, 1),
            createdAt: DateTime.utc(2026, 1, 1),
            rating: 6,
          ),
          _reading(
            id: 'later-created',
            startedOn: DateTime.utc(2026, 1, 2),
            finishedOn: DateTime.utc(2026, 2, 1),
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
            finishedOn: DateTime.utc(2026, 1, 1),
            rating: 5,
            deletedAt: DateTime.utc(2026, 2, 1),
          ),
        ]),
        isNull,
      );
    });
  });
}

Reading _reading({
  required String id,
  ReadingStatus status = ReadingStatus.finished,
  DateTime? startedOn,
  required DateTime? finishedOn,
  DateTime? createdAt,
  required int? rating,
  DateTime? deletedAt,
}) {
  return Reading(
    id: id,
    workId: 'work',
    copyId: null,
    startedOn: startedOn ?? DateTime.utc(2026, 1, 1),
    finishedOn: finishedOn,
    status: status,
    ratingHalfStars: rating,
    createdAt: createdAt ?? DateTime.utc(2026, 1, 1),
    updatedAt: createdAt ?? DateTime.utc(2026, 1, 1),
    deletedAt: deletedAt,
  );
}
