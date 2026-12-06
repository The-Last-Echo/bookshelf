import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/reading.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = PartialDate(year: 2026, month: 1, day: 1);

  Reading reading(String id, ReadingStatus status, {DateTime? deletedAt}) =>
      Reading(
        id: id,
        workId: 'work',
        copyId: null,
        startedOn: DateTime.utc(2025, 1, 1),
        finishedOn: status == ReadingStatus.inProgress ? null : day,
        status: status,
        ratingHalfStars: null,
        createdAt: DateTime.utc(2025, 1, 1),
        updatedAt: DateTime.utc(2025, 1, 1),
        deletedAt: deletedAt,
      );

  test('status is nonLu when no non-deleted reading exists', () {
    expect(LibraryStatus.fromReadings([]), LibraryStatus.nonLu);
    expect(
      LibraryStatus.fromReadings([
        reading(
          'deleted',
          ReadingStatus.inProgress,
          deletedAt: DateTime.utc(2026),
        ),
      ]),
      LibraryStatus.nonLu,
    );
  });

  test('status is enCours when a reading is in progress', () {
    expect(
      LibraryStatus.fromReadings([
        reading('finished', ReadingStatus.finished),
        reading('abandoned', ReadingStatus.abandoned),
        reading('in-progress', ReadingStatus.inProgress),
      ]),
      LibraryStatus.enCours,
    );
  });

  test('status is lu when finished readings exist without an active one', () {
    expect(
      LibraryStatus.fromReadings([
        reading('finished', ReadingStatus.finished),
        reading('abandoned', ReadingStatus.abandoned),
      ]),
      LibraryStatus.lu,
    );
  });

  test('status is abandonne when only abandoned readings exist', () {
    expect(
      LibraryStatus.fromReadings([
        reading('abandoned', ReadingStatus.abandoned),
      ]),
      LibraryStatus.abandonne,
    );
  });

  test('status ignores deleted readings when choosing a status', () {
    expect(
      LibraryStatus.fromReadings([
        reading(
          'deleted-in-progress',
          ReadingStatus.inProgress,
          deletedAt: DateTime.utc(2026),
        ),
        reading('finished', ReadingStatus.finished),
      ]),
      LibraryStatus.lu,
    );
  });

  test('rereading a finished work makes its library status enCours', () {
    expect(
      LibraryStatus.fromReadings([
        reading('finished', ReadingStatus.finished),
        reading('reread', ReadingStatus.inProgress),
      ]),
      LibraryStatus.enCours,
    );
  });
}
