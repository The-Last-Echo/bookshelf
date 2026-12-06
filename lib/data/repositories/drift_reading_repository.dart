import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/reading.dart';
import '../../domain/models/reading_progress_entry.dart';
import '../../domain/models/reading_with_progress.dart';
import '../../domain/partial_date.dart';
import '../../domain/repositories/reading_errors.dart';
import '../../domain/repositories/reading_repository.dart';
import '../database/app_database.dart';

class DriftReadingRepository implements ReadingRepository {
  DriftReadingRepository(
    this._database, {
    String Function()? idGenerator,
    DateTime Function()? clock,
  }) : _idGenerator = idGenerator ?? const Uuid().v4,
       _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  @override
  Future<Reading> startReading(String workId, DateTime startedOn) async {
    final normalizedStart = _calendarDate(startedOn);
    _validateNotFuture(normalizedStart);

    return _database.transaction(() async {
      final work =
          await (_database.select(
                _database.works,
              )..where((row) => row.id.equals(workId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (work == null) {
        throw WorkNotFoundException(workId);
      }

      final activeReadings =
          await (_database.select(_database.readings)..where(
                (row) =>
                    row.workId.equals(workId) &
                    row.status.equals(ReadingStatus.inProgress.databaseValue) &
                    row.deletedAt.isNull(),
              ))
              .get();
      if (activeReadings.isNotEmpty) {
        throw ReadingAlreadyInProgressException(workId);
      }

      final copyId = await _uniqueNonDeletedCopyId(workId);
      final now = _now();
      final row = await _database
          .into(_database.readings)
          .insertReturning(
            ReadingsCompanion.insert(
              id: Value(_idGenerator()),
              workId: workId,
              copyId: Value(copyId),
              startedAt: Value(normalizedStart),
              status: ReadingStatus.inProgress.databaseValue,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return _mapReading(row);
    });
  }

  @override
  Future<Reading> markAsRead(
    String workId, {
    PartialDate? finishedOn,
    DateTime? startedOn,
    int? ratingHalfStars,
  }) async {
    _validateRating(ratingHalfStars);
    final normalizedStart = startedOn == null ? null : _calendarDate(startedOn);
    if (normalizedStart != null) {
      _validateNotFuture(normalizedStart);
    }
    if (finishedOn != null && finishedOn.isInFuture(_clock)) {
      throw ReadingDateInFutureException();
    }
    if (normalizedStart != null &&
        finishedOn != null &&
        normalizedStart.isAfter(finishedOn.lastDayOfPeriod)) {
      throw InvalidReadingDateRangeException();
    }

    return _database.transaction(() async {
      final work =
          await (_database.select(
                _database.works,
              )..where((row) => row.id.equals(workId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (work == null) {
        throw WorkNotFoundException(workId);
      }

      final activeReadings =
          await (_database.select(_database.readings)..where(
                (row) =>
                    row.workId.equals(workId) &
                    row.status.equals(ReadingStatus.inProgress.databaseValue) &
                    row.deletedAt.isNull(),
              ))
              .get();
      if (activeReadings.isNotEmpty) {
        throw ReadingAlreadyInProgressException(workId);
      }

      final now = _now();
      final row = await _database
          .into(_database.readings)
          .insertReturning(
            ReadingsCompanion.insert(
              id: Value(_idGenerator()),
              workId: workId,
              copyId: Value(await _uniqueNonDeletedCopyId(workId)),
              startedAt: Value(normalizedStart),
              finishedAt: Value(finishedOn?.storedDate),
              finishedPrecision: Value(finishedOn?.precision.databaseValue),
              status: ReadingStatus.finished.databaseValue,
              ratingHalfStars: Value(ratingHalfStars),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return _mapReading(row);
    });
  }

  @override
  Future<ReadingProgressEntry> recordProgress(
    String readingId,
    int currentPage,
  ) async {
    return _database.transaction(() async {
      final row = await _findReading(readingId);
      if (row == null) {
        throw ReadingNotFoundException(readingId);
      }
      if (row.status != ReadingStatus.inProgress.databaseValue) {
        throw ReadingNotInProgressException(readingId);
      }

      final pageCount = await _pageCountForReading(row);
      if (currentPage < 0 || (pageCount != null && currentPage > pageCount)) {
        throw InvalidReadingPageException(currentPage, pageCount);
      }

      final now = _now();
      final progress = await _database
          .into(_database.readingProgress)
          .insertReturning(
            ReadingProgressCompanion.insert(
              id: Value(_idGenerator()),
              readingId: readingId,
              recordedAt: now,
              currentPage: currentPage,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await (_database.update(_database.readings)
            ..where((reading) => reading.id.equals(readingId)))
          .write(ReadingsCompanion(updatedAt: Value(now)));
      return _mapProgress(progress);
    });
  }

  @override
  Future<Reading> finishReading(
    String readingId,
    DateTime finishedOn, {
    int? ratingHalfStars,
  }) async {
    _validateRating(ratingHalfStars);
    final normalizedFinish = _calendarDate(finishedOn);

    return _database.transaction(() async {
      final row = await _findReading(readingId);
      if (row == null) {
        throw ReadingNotFoundException(readingId);
      }
      if (row.status != ReadingStatus.inProgress.databaseValue) {
        throw ReadingNotInProgressException(readingId);
      }
      _validateDateRange(row.startedAt!, normalizedFinish);
      _validateNotFuture(normalizedFinish);

      final now = _now();
      await (_database.update(
        _database.readings,
      )..where((reading) => reading.id.equals(readingId))).write(
        ReadingsCompanion(
          finishedAt: Value(normalizedFinish),
          finishedPrecision: const Value('day'),
          status: Value(ReadingStatus.finished.databaseValue),
          ratingHalfStars: Value(ratingHalfStars),
          updatedAt: Value(now),
        ),
      );
      return _mapReading((await _findReading(readingId))!);
    });
  }

  @override
  Future<Reading> abandonReading(String readingId, DateTime endedOn) async {
    final normalizedEnd = _calendarDate(endedOn);

    return _database.transaction(() async {
      final row = await _findReading(readingId);
      if (row == null) {
        throw ReadingNotFoundException(readingId);
      }
      if (row.status != ReadingStatus.inProgress.databaseValue) {
        throw ReadingNotInProgressException(readingId);
      }
      _validateDateRange(row.startedAt!, normalizedEnd);
      _validateNotFuture(normalizedEnd);

      final now = _now();
      await (_database.update(
        _database.readings,
      )..where((reading) => reading.id.equals(readingId))).write(
        ReadingsCompanion(
          finishedAt: Value(normalizedEnd),
          finishedPrecision: const Value('day'),
          status: Value(ReadingStatus.abandoned.databaseValue),
          ratingHalfStars: const Value(null),
          updatedAt: Value(now),
        ),
      );
      return _mapReading((await _findReading(readingId))!);
    });
  }

  @override
  Future<Reading> setRating(String readingId, int? ratingHalfStars) async {
    _validateRating(ratingHalfStars);

    return _database.transaction(() async {
      final row = await _findReading(readingId);
      if (row == null) {
        throw ReadingNotFoundException(readingId);
      }
      if (row.status != ReadingStatus.finished.databaseValue) {
        throw ReadingNotFinishedException(readingId);
      }

      final now = _now();
      await (_database.update(
        _database.readings,
      )..where((reading) => reading.id.equals(readingId))).write(
        ReadingsCompanion(
          ratingHalfStars: Value(ratingHalfStars),
          updatedAt: Value(now),
        ),
      );
      return _mapReading((await _findReading(readingId))!);
    });
  }

  @override
  Future<void> deleteReading(String readingId) async {
    await _database.transaction(() async {
      final row = await _findReading(readingId);
      if (row == null) {
        throw ReadingNotFoundException(readingId);
      }
      final now = _now();
      await (_database.update(
        _database.readings,
      )..where((reading) => reading.id.equals(readingId))).write(
        ReadingsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
    });
  }

  @override
  Stream<List<ReadingWithProgress>> watchReadings(String workId) {
    return _database
        .customSelect(
          '''
          SELECT
            r.id,
            r.work_id,
            r.copy_id,
            r.started_at,
            r.finished_at,
            r.finished_precision,
            r.status,
            r.rating_half_stars,
            r.created_at,
            r.updated_at,
            r.deleted_at,
            p.id AS progress_id,
            p.recorded_at,
            p.current_page,
            p.created_at AS progress_created_at,
            p.updated_at AS progress_updated_at,
            p.deleted_at AS progress_deleted_at,
            COALESCE(
              (SELECT CASE WHEN e.page_count > 0 THEN e.page_count END
               FROM copies c
               INNER JOIN editions e ON e.id = c.edition_id
               WHERE c.id = r.copy_id
               LIMIT 1),
              CASE
                WHEN (SELECT COUNT(*) FROM editions e
                      WHERE e.work_id = r.work_id AND e.deleted_at IS NULL) = 1
                THEN (SELECT CASE WHEN e.page_count > 0 THEN e.page_count END
                      FROM editions e
                      WHERE e.work_id = r.work_id AND e.deleted_at IS NULL
                      LIMIT 1)
              END
            ) AS page_count
          FROM readings r
          LEFT JOIN reading_progress p ON p.id = (
            SELECT latest.id
            FROM reading_progress latest
            WHERE latest.reading_id = r.id AND latest.deleted_at IS NULL
            ORDER BY latest.recorded_at DESC, latest.rowid DESC
            LIMIT 1
          )
          WHERE r.work_id = ? AND r.deleted_at IS NULL
          ORDER BY COALESCE(r.started_at, r.finished_at) DESC,
                   r.created_at DESC, r.id DESC
          ''',
          variables: [Variable.withString(workId)],
          readsFrom: {
            _database.readings,
            _database.readingProgress,
            _database.copies,
            _database.editions,
          },
        )
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => ReadingWithProgress(
                  reading: Reading(
                    id: row.read<String>('id'),
                    workId: row.read<String>('work_id'),
                    copyId: row.read<String?>('copy_id'),
                    startedOn: row.read<DateTime?>('started_at')?.toUtc(),
                    finishedOn: _mapFinishedOn(
                      row.read<DateTime?>('finished_at'),
                      row.read<String?>('finished_precision'),
                    ),
                    status: ReadingStatus.fromDatabaseValue(
                      row.read<String>('status'),
                    ),
                    ratingHalfStars: row.read<int?>('rating_half_stars'),
                    createdAt: row.read<DateTime>('created_at').toUtc(),
                    updatedAt: row.read<DateTime>('updated_at').toUtc(),
                    deletedAt: row.read<DateTime?>('deleted_at')?.toUtc(),
                  ),
                  latestProgress: _mapProgressFromQuery(row),
                  pageCount: row.read<int?>('page_count'),
                ),
              )
              .toList(),
        );
  }

  Future<String?> _uniqueNonDeletedCopyId(String workId) async {
    final editions = await (_database.select(
      _database.editions,
    )..where((edition) => edition.workId.equals(workId))).get();
    if (editions.isEmpty) {
      return null;
    }

    final copies =
        await (_database.select(_database.copies)..where(
              (copy) =>
                  copy.editionId.isIn(editions.map((edition) => edition.id)) &
                  copy.deletedAt.isNull(),
            ))
            .get();
    return copies.length == 1 ? copies.single.id : null;
  }

  Future<int?> _pageCountForReading(ReadingRow reading) async {
    if (reading.copyId != null) {
      final query = _database.select(_database.editions).join([
        innerJoin(
          _database.copies,
          _database.copies.editionId.equalsExp(_database.editions.id),
        ),
      ])..where(_database.copies.id.equals(reading.copyId!));
      final editionForCopy = (await query.getSingleOrNull())?.readTable(
        _database.editions,
      );
      final copyPageCount = editionForCopy?.pageCount;
      if (copyPageCount != null && copyPageCount > 0) {
        return copyPageCount;
      }
    }

    final editions =
        await (_database.select(_database.editions)..where(
              (edition) =>
                  edition.workId.equals(reading.workId) &
                  edition.deletedAt.isNull(),
            ))
            .get();
    final pageCount = editions.length == 1 ? editions.single.pageCount : null;
    return pageCount != null && pageCount > 0 ? pageCount : null;
  }

  Future<ReadingRow?> _findReading(String readingId) {
    return (_database.select(_database.readings)..where(
          (reading) =>
              reading.id.equals(readingId) & reading.deletedAt.isNull(),
        ))
        .getSingleOrNull();
  }

  Reading _mapReading(ReadingRow row) => Reading(
    id: row.id,
    workId: row.workId,
    copyId: row.copyId,
    startedOn: row.startedAt?.toUtc(),
    finishedOn: row.finishedAt == null
        ? null
        : PartialDate.fromStorage(
            row.finishedAt!.toUtc(),
            row.finishedPrecision!,
          ),
    status: ReadingStatus.fromDatabaseValue(row.status),
    ratingHalfStars: row.ratingHalfStars,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  );

  ReadingProgressEntry _mapProgress(ReadingProgressRow row) =>
      ReadingProgressEntry(
        id: row.id,
        readingId: row.readingId,
        recordedAt: row.recordedAt.toUtc(),
        currentPage: row.currentPage,
        createdAt: row.createdAt.toUtc(),
        updatedAt: row.updatedAt.toUtc(),
        deletedAt: row.deletedAt?.toUtc(),
      );

  ReadingProgressEntry? _mapProgressFromQuery(QueryRow row) {
    final id = row.read<String?>('progress_id');
    if (id == null) {
      return null;
    }
    return ReadingProgressEntry(
      id: id,
      readingId: row.read<String>('id'),
      recordedAt: row.read<DateTime>('recorded_at').toUtc(),
      currentPage: row.read<int>('current_page'),
      createdAt: row.read<DateTime>('progress_created_at').toUtc(),
      updatedAt: row.read<DateTime>('progress_updated_at').toUtc(),
      deletedAt: row.read<DateTime?>('progress_deleted_at')?.toUtc(),
    );
  }

  DateTime _calendarDate(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  PartialDate? _mapFinishedOn(DateTime? date, String? precision) {
    if (date == null) {
      return null;
    }
    return PartialDate.fromStorage(date.toUtc(), precision!);
  }

  DateTime _today() {
    final now = _clock();
    return DateTime.utc(now.year, now.month, now.day);
  }

  DateTime _now() => _clock().toUtc();

  void _validateNotFuture(DateTime date) {
    if (date.isAfter(_today())) {
      throw ReadingDateInFutureException();
    }
  }

  void _validateDateRange(DateTime startedOn, DateTime endedOn) {
    if (endedOn.isBefore(startedOn)) {
      throw InvalidReadingDateRangeException();
    }
  }

  void _validateRating(int? ratingHalfStars) {
    if (ratingHalfStars != null &&
        (ratingHalfStars < 1 || ratingHalfStars > 10)) {
      throw InvalidReadingRatingException(ratingHalfStars);
    }
  }
}
