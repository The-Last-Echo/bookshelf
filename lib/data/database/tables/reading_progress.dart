part of '../app_database.dart';

@TableIndex(name: 'reading_progress_deleted_at_idx', columns: {#deletedAt})
@DataClassName('ReadingProgressRow')
class ReadingProgress extends CommonTable {
  TextColumn get readingId => text()();

  DateTimeColumn get recordedAt =>
      dateTime().map(const UtcDateTimeConverter())();

  IntColumn get currentPage => integer()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (reading_id) REFERENCES readings (id)',
  ];
}
