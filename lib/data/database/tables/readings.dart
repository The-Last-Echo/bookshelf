part of '../app_database.dart';

@TableIndex(name: 'readings_work_id_idx', columns: {#workId})
@TableIndex(name: 'readings_deleted_at_idx', columns: {#deletedAt})
@DataClassName('ReadingRow')
class Readings extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get copyId => text().nullable()();

  DateTimeColumn get startedAt =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  DateTimeColumn get finishedAt =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  TextColumn get finishedPrecision => text().nullable()();

  TextColumn get status => text().customConstraint(
    "NOT NULL CHECK (status IN ('in_progress', 'finished', 'abandoned'))",
  )();

  IntColumn get ratingHalfStars => integer().nullable().customConstraint(
    'CHECK (rating_half_stars IS NULL OR rating_half_stars BETWEEN 1 AND 10)',
  )();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
    'FOREIGN KEY (copy_id) REFERENCES copies (id)',
    "CHECK (finished_precision IS NULL OR finished_precision IN ('day', 'month', 'year'))",
    'CHECK ((finished_at IS NULL) = (finished_precision IS NULL))',
    "CHECK (status <> 'in_progress' OR started_at IS NOT NULL)",
  ];
}
