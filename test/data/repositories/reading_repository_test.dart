import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/reading.dart';
import 'package:bookshelf/domain/models/reading_with_progress.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:bookshelf/domain/repositories/reading_errors.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftReadingRepository repository;
  late DateTime now;
  var nextId = 0;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime(2026, 6, 20, 12);
    nextId = 0;
    repository = DriftReadingRepository(
      database,
      idGenerator: () => 'generated-${nextId++}',
      clock: () => now,
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<String> createWork({
    List<int?> pageCounts = const [],
    List<int> copyEditionIndexes = const [],
    BorrowDraft? borrowDraft,
  }) async {
    final work = await database
        .into(database.works)
        .insertReturning(WorksCompanion.insert(title: 'Reading work'));
    final editions = <EditionRow>[];
    for (final pageCount in pageCounts) {
      editions.add(
        await database
            .into(database.editions)
            .insertReturning(
              EditionsCompanion.insert(
                workId: work.id,
                pageCount: Value(pageCount),
              ),
            ),
      );
    }
    for (final editionIndex in copyEditionIndexes) {
      final copy = await database
          .into(database.copies)
          .insertReturning(
            CopiesCompanion.insert(
              editionId: editions[editionIndex].id,
              ownership: borrowDraft == null ? 'owned' : 'borrowed',
            ),
          );
      if (borrowDraft != null) {
        await database
            .into(database.loans)
            .insert(
              LoansCompanion.insert(
                copyId: copy.id,
                direction: 'borrowed',
                personName: borrowDraft.personName.trim(),
                startDate: DateTime.utc(
                  borrowDraft.startedOn.year,
                  borrowDraft.startedOn.month,
                  borrowDraft.startedOn.day,
                ),
                dueDate: Value(
                  borrowDraft.dueOn == null
                      ? null
                      : DateTime.utc(
                          borrowDraft.dueOn!.year,
                          borrowDraft.dueOn!.month,
                          borrowDraft.dueOn!.day,
                        ),
                ),
              ),
            );
      }
    }
    return work.id;
  }

  test(
    'links only the unique non-deleted copy, including borrowed copies',
    () async {
      final withoutCopy = await createWork(pageCounts: [100]);
      final oneBorrowedCopy = await createWork(
        pageCounts: [100],
        copyEditionIndexes: [0],
        borrowDraft: BorrowDraft(
          personName: 'Alex Martin',
          startedOn: DateTime(2026, 6, 1),
        ),
      );
      final twoCopies = await createWork(
        pageCounts: [100],
        copyEditionIndexes: [0, 0],
      );

      expect(
        (await repository.startReading(
          withoutCopy,
          DateTime(2026, 6, 1),
        )).copyId,
        isNull,
      );
      final borrowedReading = await repository.startReading(
        oneBorrowedCopy,
        DateTime(2026, 6, 1),
      );
      final borrowedEdition =
          await (database.select(database.editions)
                ..where((edition) => edition.workId.equals(oneBorrowedCopy)))
              .getSingle();
      final copyId =
          (await (database.select(
                    database.copies,
                  )..where((copy) => copy.editionId.equals(borrowedEdition.id)))
                  .getSingle())
              .id;
      expect(borrowedReading.copyId, copyId);
      expect(
        (await repository.startReading(twoCopies, DateTime(2026, 6, 1))).copyId,
        isNull,
      );
    },
  );

  test(
    'rejects a second in-progress reading and a future start date',
    () async {
      final workId = await createWork();
      await repository.startReading(workId, DateTime(2026, 6, 1));

      await expectLater(
        repository.startReading(workId, DateTime(2026, 6, 2)),
        throwsA(isA<ReadingAlreadyInProgressException>()),
      );
      await expectLater(
        repository.startReading('another-work', DateTime(2026, 6, 21)),
        throwsA(isA<ReadingDateInFutureException>()),
      );
    },
  );

  test('markAsRead stores exact dates and ratings without progress', () async {
    final workId = await createWork();
    final reading = await repository.markAsRead(
      workId,
      startedOn: DateTime(2026, 6, 2, 23),
      finishedOn: PartialDate(year: 2026, month: 6, day: 10),
      ratingHalfStars: 9,
    );

    expect(reading.status, ReadingStatus.finished);
    expect(reading.startedOn, DateTime.utc(2026, 6, 2));
    expect(reading.finishedOn, PartialDate(year: 2026, month: 6, day: 10));
    expect(reading.ratingHalfStars, 9);
    final stored = await (database.select(
      database.readings,
    )..where((row) => row.id.equals(reading.id))).getSingle();
    expect(stored.finishedAt, DateTime.utc(2026, 6, 10));
    expect(stored.finishedPrecision, 'day');
    expect(await database.select(database.readingProgress).get(), isEmpty);
  });

  test('markAsRead allows unknown, year-only and month-only dates', () async {
    final unknown = await repository.markAsRead(await createWork());
    final year = await repository.markAsRead(
      await createWork(),
      finishedOn: PartialDate(year: 2025),
    );
    final month = await repository.markAsRead(
      await createWork(),
      finishedOn: PartialDate(year: 2026, month: 5),
    );

    expect(unknown.startedOn, isNull);
    expect(unknown.finishedOn, isNull);
    expect(year.finishedOn?.storedDate, DateTime.utc(2025, 1, 1));
    expect(year.finishedOn?.precision, PartialDatePrecision.year);
    expect(month.finishedOn?.storedDate, DateTime.utc(2026, 5, 1));
    expect(month.finishedOn?.precision, PartialDatePrecision.month);
    expect(await database.select(database.readingProgress).get(), isEmpty);
  });

  test('markAsRead rejects ratings outside the supported range', () async {
    for (final rating in [0, 11]) {
      await expectLater(
        repository.markAsRead(await createWork(), ratingHalfStars: rating),
        throwsA(isA<InvalidReadingRatingException>()),
      );
    }
  });

  test('markAsRead rejects future years, months and days', () async {
    final futureDates = [
      PartialDate(year: 2027),
      PartialDate(year: 2026, month: 7),
      PartialDate(year: 2026, month: 6, day: 21),
    ];
    for (final finishedOn in futureDates) {
      await expectLater(
        repository.markAsRead(await createWork(), finishedOn: finishedOn),
        throwsA(isA<ReadingDateInFutureException>()),
      );
    }
  });

  test('markAsRead rejects a start date after the end period', () async {
    await expectLater(
      repository.markAsRead(
        await createWork(),
        startedOn: DateTime(2026, 6, 1),
        finishedOn: PartialDate(year: 2026, month: 5),
      ),
      throwsA(isA<InvalidReadingDateRangeException>()),
    );
  });

  test(
    'markAsRead accepts a start date on the last day of the end period',
    () async {
      final reading = await repository.markAsRead(
        await createWork(),
        startedOn: DateTime(2026, 5, 31),
        finishedOn: PartialDate(year: 2026, month: 5),
      );

      expect(reading.startedOn, DateTime.utc(2026, 5, 31));
      expect(reading.finishedOn?.lastDayOfPeriod, DateTime.utc(2026, 5, 31));
    },
  );

  test('markAsRead rejects a work with an in-progress reading', () async {
    final workId = await createWork();
    await repository.startReading(workId, DateTime(2026, 6, 1));

    await expectLater(
      repository.markAsRead(workId),
      throwsA(isA<ReadingAlreadyInProgressException>()),
    );
  });

  test('treats a soft-deleted work as not found', () async {
    final workId = await createWork();
    await (database.update(database.works)
          ..where((work) => work.id.equals(workId)))
        .write(WorksCompanion(deletedAt: Value(now)));

    await expectLater(
      repository.startReading(workId, DateTime(2026, 6, 1)),
      throwsA(isA<WorkNotFoundException>()),
    );
  });

  test('records immutable progress and exposes the latest value', () async {
    final workId = await createWork(pageCounts: [100]);
    final reading = await repository.startReading(workId, DateTime(2026, 6, 1));
    await repository.recordProgress(reading.id, 12);
    now = now.add(const Duration(minutes: 1));
    await repository.recordProgress(reading.id, 40);

    final rows = await database.select(database.readingProgress).get();
    expect(rows.map((row) => row.currentPage), [12, 40]);
    final iterator = StreamIterator(repository.watchReadings(workId));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.latestProgress?.currentPage, 40);
    expect(iterator.current.single.progressPercent, 40);
    await iterator.cancel();
  });

  test(
    'rejects invalid pages but allows any nonnegative page when unknown',
    () async {
      final knownWork = await createWork(pageCounts: [30]);
      final knownReading = await repository.startReading(
        knownWork,
        DateTime(2026, 6, 1),
      );
      for (final page in [-1, 31]) {
        await expectLater(
          repository.recordProgress(knownReading.id, page),
          throwsA(isA<InvalidReadingPageException>()),
        );
      }

      final unknownWork = await createWork(pageCounts: [null, null]);
      final unknownReading = await repository.startReading(
        unknownWork,
        DateTime(2026, 6, 1),
      );
      expect(
        (await repository.recordProgress(unknownReading.id, 500)).currentPage,
        500,
      );
    },
  );

  test('rejects progress when the reading is not in progress', () async {
    final workId = await createWork();
    final reading = await repository.startReading(workId, DateTime(2026, 6, 1));
    await repository.finishReading(reading.id, DateTime(2026, 6, 2));

    await expectLater(
      repository.recordProgress(reading.id, 1),
      throwsA(isA<ReadingNotInProgressException>()),
    );
  });

  test('resolves pages from the reading copy or the only edition', () async {
    final copiedWork = await createWork(
      pageCounts: [80, 160],
      copyEditionIndexes: [0],
    );
    final onlyEditionWork = await createWork(pageCounts: [50]);
    final multipleEditionWork = await createWork(pageCounts: [50, 80]);

    final copiedReading = await repository.startReading(
      copiedWork,
      DateTime(2026, 6, 1),
    );
    final singleEditionReading = await repository.startReading(
      onlyEditionWork,
      DateTime(2026, 6, 1),
    );
    final multipleEditionReading = await repository.startReading(
      multipleEditionWork,
      DateTime(2026, 6, 1),
    );

    final copied = await _watchSingle(repository, copiedWork);
    final singleEdition = await _watchSingle(repository, onlyEditionWork);
    final multipleEditions = await _watchSingle(
      repository,
      multipleEditionWork,
    );
    expect(copied.single.reading.id, copiedReading.id);
    expect(copied.single.pageCount, 80);
    expect(singleEdition.single.reading.id, singleEditionReading.id);
    expect(singleEdition.single.pageCount, 50);
    expect(multipleEditions.single.reading.id, multipleEditionReading.id);
    expect(multipleEditions.single.pageCount, isNull);
  });

  test(
    'finishes with a date and nullable rating without adding progress',
    () async {
      final workId = await createWork();
      final reading = await repository.startReading(
        workId,
        DateTime(2026, 6, 1),
      );
      await repository.recordProgress(reading.id, 4);
      final finished = await repository.finishReading(
        reading.id,
        DateTime(2026, 6, 15),
      );

      expect(finished.status, ReadingStatus.finished);
      expect(finished.finishedOn, PartialDate(year: 2026, month: 6, day: 15));
      expect(finished.ratingHalfStars, isNull);
      final stored = await (database.select(
        database.readings,
      )..where((row) => row.id.equals(reading.id))).getSingle();
      expect(stored.finishedPrecision, 'day');
      final progress = await database.select(database.readingProgress).get();
      expect(progress, hasLength(1));
      expect(progress.single.currentPage, 4);
    },
  );

  test('rejects invalid ratings and a finish date before the start', () async {
    final workId = await createWork();
    final reading = await repository.startReading(
      workId,
      DateTime(2026, 6, 10),
    );
    for (final rating in [0, 11]) {
      await expectLater(
        repository.finishReading(
          reading.id,
          DateTime(2026, 6, 15),
          ratingHalfStars: rating,
        ),
        throwsA(isA<InvalidReadingRatingException>()),
      );
    }
    await expectLater(
      repository.finishReading(reading.id, DateTime(2026, 6, 9)),
      throwsA(isA<InvalidReadingDateRangeException>()),
    );
    await expectLater(
      repository.finishReading(reading.id, DateTime(2026, 6, 21)),
      throwsA(isA<ReadingDateInFutureException>()),
    );
    await expectLater(
      repository.abandonReading(reading.id, DateTime(2026, 6, 21)),
      throwsA(isA<ReadingDateInFutureException>()),
    );
  });

  test('rejects a future finish date', () async {
    final workId = await createWork();
    final reading = await repository.startReading(
      workId,
      DateTime(2026, 6, 10),
    );

    await expectLater(
      repository.finishReading(reading.id, DateTime(2026, 6, 21)),
      throwsA(isA<ReadingDateInFutureException>()),
    );
  });

  test('rejects a future abandonment date', () async {
    final workId = await createWork();
    final reading = await repository.startReading(
      workId,
      DateTime(2026, 6, 10),
    );

    await expectLater(
      repository.abandonReading(reading.id, DateTime(2026, 6, 21)),
      throwsA(isA<ReadingDateInFutureException>()),
    );
  });

  test('rejects abandoning before the start date', () async {
    final workId = await createWork();
    final reading = await repository.startReading(
      workId,
      DateTime(2026, 6, 10),
    );

    await expectLater(
      repository.abandonReading(reading.id, DateTime(2026, 6, 9)),
      throwsA(isA<InvalidReadingDateRangeException>()),
    );
  });

  test('abandons with finishedAt and cannot be rated', () async {
    final workId = await createWork();
    final reading = await repository.startReading(workId, DateTime(2026, 6, 1));
    final abandoned = await repository.abandonReading(
      reading.id,
      DateTime(2026, 6, 10),
    );

    expect(abandoned.status, ReadingStatus.abandoned);
    expect(abandoned.finishedOn, PartialDate(year: 2026, month: 6, day: 10));
    expect(abandoned.ratingHalfStars, isNull);
    final stored = await (database.select(
      database.readings,
    )..where((row) => row.id.equals(reading.id))).getSingle();
    expect(stored.finishedPrecision, 'day');
    await expectLater(
      repository.setRating(reading.id, 5),
      throwsA(isA<ReadingNotFinishedException>()),
    );
  });

  test('setRating accepts the range and null removes the rating', () async {
    final workId = await createWork();
    final reading = await repository.startReading(workId, DateTime(2026, 6, 1));
    await repository.finishReading(
      reading.id,
      DateTime(2026, 6, 2),
      ratingHalfStars: 1,
    );
    expect((await repository.setRating(reading.id, 10)).ratingHalfStars, 10);
    expect(
      (await repository.setRating(reading.id, null)).ratingHalfStars,
      isNull,
    );
  });

  test('allows rereading and orders the latest start first', () async {
    final workId = await createWork();
    final first = await repository.startReading(workId, DateTime(2026, 6, 1));
    await repository.finishReading(first.id, DateTime(2026, 6, 5));
    final second = await repository.startReading(workId, DateTime(2026, 6, 6));

    final readings = await _watchSingle(repository, workId);
    expect(readings.map((item) => item.reading.id), [second.id, first.id]);
  });

  test('allows rereading after a book was marked as read', () async {
    final workId = await createWork();
    final finished = await repository.markAsRead(workId);
    final reread = await repository.startReading(workId, DateTime(2026, 6, 20));

    expect(finished.status, ReadingStatus.finished);
    expect(reread.status, ReadingStatus.inProgress);
    expect(
      (await _watchSingle(repository, workId)).first.reading.id,
      reread.id,
    );
  });

  test(
    'watchReadings sorts partial and unknown dates with undated last',
    () async {
      final workId = await createWork();
      final oldest = await repository.markAsRead(
        workId,
        finishedOn: PartialDate(year: 2025),
      );
      final newest = await repository.markAsRead(
        workId,
        finishedOn: PartialDate(year: 2026, month: 5),
      );
      final undated = await repository.markAsRead(workId);
      expect(
        (await _watchSingle(repository, workId)).map((item) => item.reading.id),
        [newest.id, oldest.id, undated.id],
      );
      expect(oldest.finishedOn?.year, 2025);
      expect(undated.finishedOn, isNull);
    },
  );

  test('soft deletion hides a reading with no dates', () async {
    final workId = await createWork();
    final reading = await repository.markAsRead(workId);
    await repository.deleteReading(reading.id);

    expect(await _watchSingle(repository, workId), isEmpty);
    final stored = await (database.select(
      database.readings,
    )..where((row) => row.id.equals(reading.id))).getSingle();
    expect(stored.deletedAt, isNotNull);
  });

  test('soft deletion hides a reading and permits another start', () async {
    final workId = await createWork();
    final first = await repository.startReading(workId, DateTime(2026, 6, 1));
    await repository.deleteReading(first.id);

    final second = await repository.startReading(workId, DateTime(2026, 6, 2));
    expect(
      (await _watchSingle(repository, workId)).single.reading.id,
      second.id,
    );
    final storedReadings = await database.select(database.readings).get();
    expect(storedReadings, hasLength(2));
    expect(
      storedReadings.singleWhere((reading) => reading.id == first.id).deletedAt,
      isNotNull,
    );
    expect(
      storedReadings
          .singleWhere((reading) => reading.id == second.id)
          .deletedAt,
      isNull,
    );
  });

  test('stores user-selected dates as UTC calendar dates', () async {
    final workId = await createWork();
    final reading = await repository.startReading(
      workId,
      DateTime(2026, 6, 18, 23, 45),
    );
    expect(reading.startedOn, DateTime.utc(2026, 6, 18));
    expect(reading.startedOn?.isUtc, isTrue);
    final stored = await (database.select(
      database.readings,
    )..where((row) => row.id.equals(reading.id))).getSingle();
    expect(stored.startedAt, DateTime.utc(2026, 6, 18));
  });

  test('watchReadings updates after progress is recorded', () async {
    final workId = await createWork(pageCounts: [100]);
    final reading = await repository.startReading(workId, DateTime(2026, 6, 1));
    final iterator = StreamIterator(repository.watchReadings(workId));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.latestProgress, isNull);

    await repository.recordProgress(reading.id, 25);
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.latestProgress?.currentPage, 25);
    await iterator.cancel();
  });
}

Future<List<ReadingWithProgress>> _watchSingle(
  DriftReadingRepository repository,
  String workId,
) async {
  final iterator = StreamIterator(repository.watchReadings(workId));
  expect(await iterator.moveNext(), isTrue);
  final readings = iterator.current;
  await iterator.cancel();
  return readings;
}
