import '../../domain/models/library_statistics.dart';
import '../../domain/models/loan.dart';
import '../../domain/models/reading.dart';
import '../../domain/partial_date.dart';
import '../../domain/repositories/statistics_repository.dart';
import '../database/app_database.dart';

class DriftStatisticsRepository implements StatisticsRepository {
  DriftStatisticsRepository(this._database);

  final AppDatabase _database;

  @override
  Stream<StatisticsSnapshot> watchStatisticsSnapshot() {
    return _database
        .customSelect(
          'SELECT id FROM works WHERE deleted_at IS NULL',
          readsFrom: {
            _database.works,
            _database.readings,
            _database.editions,
            _database.copies,
            _database.loans,
            _database.genres,
            _database.workGenres,
          },
        )
        .watch()
        .asyncMap((_) => _loadStatisticsSnapshot());
  }

  Future<StatisticsSnapshot> _loadStatisticsSnapshot() async {
    final workRows = await (_database.select(
      _database.works,
    )..where((work) => work.deletedAt.isNull())).get();

    final readingRows = await _database.customSelect('''
          WITH active_edition_counts AS (
            SELECT work_id, COUNT(*) AS edition_count,
                   MAX(page_count) AS single_page_count
            FROM editions
            WHERE deleted_at IS NULL
            GROUP BY work_id
          )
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
            CASE
              WHEN copy_edition.page_count > 0 THEN copy_edition.page_count
              WHEN edition_counts.edition_count = 1
                AND edition_counts.single_page_count > 0
              THEN edition_counts.single_page_count
            END AS page_count
          FROM readings r
          INNER JOIN works w ON w.id = r.work_id
          LEFT JOIN copies c
            ON c.id = r.copy_id AND c.deleted_at IS NULL
          LEFT JOIN editions copy_edition
            ON copy_edition.id = c.edition_id
            AND copy_edition.deleted_at IS NULL
          LEFT JOIN active_edition_counts edition_counts
            ON edition_counts.work_id = r.work_id
          WHERE w.deleted_at IS NULL AND r.deleted_at IS NULL
          ''').get();
    final readingsByWork = <String, List<StatisticsReading>>{};
    for (final row in readingRows) {
      final reading = Reading(
        id: row.read<String>('id'),
        workId: row.read<String>('work_id'),
        copyId: row.read<String?>('copy_id'),
        startedOn: row.read<DateTime?>('started_at')?.toUtc(),
        finishedOn: _mapFinishedOn(
          row.read<DateTime?>('finished_at')?.toUtc(),
          row.read<String?>('finished_precision'),
        ),
        status: ReadingStatus.fromDatabaseValue(row.read<String>('status')),
        ratingHalfStars: row.read<int?>('rating_half_stars'),
        createdAt: row.read<DateTime>('created_at').toUtc(),
        updatedAt: row.read<DateTime>('updated_at').toUtc(),
        deletedAt: row.read<DateTime?>('deleted_at')?.toUtc(),
      );
      readingsByWork
          .putIfAbsent(reading.workId, () => [])
          .add(
            StatisticsReading(
              reading: reading,
              pageCount: row.read<int?>('page_count'),
            ),
          );
    }

    final genreRows = await _database.customSelect('''
          SELECT wg.work_id, g.name
          FROM work_genres wg
          INNER JOIN works w ON w.id = wg.work_id
          INNER JOIN genres g ON g.id = wg.genre_id
          WHERE w.deleted_at IS NULL
            AND wg.deleted_at IS NULL
            AND g.deleted_at IS NULL
          ''').get();
    final genresByWork = <String, Set<String>>{};
    for (final row in genreRows) {
      genresByWork
          .putIfAbsent(row.read<String>('work_id'), () => {})
          .add(row.read<String>('name'));
    }

    final loanRows = await _database.customSelect('''
          SELECT l.id, l.copy_id, l.direction, l.person_name,
                 l.start_date, l.due_date, l.returned_date, l.created_at
          FROM loans l
          INNER JOIN copies c ON c.id = l.copy_id
          INNER JOIN editions e ON e.id = c.edition_id
          INNER JOIN works w ON w.id = e.work_id
          WHERE l.deleted_at IS NULL
            AND l.returned_date IS NULL
            AND c.deleted_at IS NULL
            AND e.deleted_at IS NULL
            AND w.deleted_at IS NULL
          ''').get();
    final activeLoans = loanRows
        .map(
          (row) => Loan(
            id: row.read<String>('id'),
            copyId: row.read<String>('copy_id'),
            direction: LoanDirection.fromDatabaseValue(
              row.read<String>('direction'),
            ),
            personName: row.read<String>('person_name'),
            startedOn: row.read<DateTime>('start_date').toUtc(),
            dueOn: row.read<DateTime?>('due_date')?.toUtc(),
            returnedOn: row.read<DateTime?>('returned_date')?.toUtc(),
            createdAt: row.read<DateTime>('created_at').toUtc(),
          ),
        )
        .toList();

    return StatisticsSnapshot(
      works: [
        for (final work in workRows)
          StatisticsWork(
            id: work.id,
            genreNames: genresByWork[work.id]?.toList() ?? const [],
            readings: readingsByWork[work.id] ?? const [],
          ),
      ],
      activeLoans: activeLoans,
    );
  }

  PartialDate? _mapFinishedOn(DateTime? date, String? precision) {
    if (date == null) return null;
    return PartialDate.fromStorage(date, precision!);
  }
}
