part of '../app_database.dart';

@TableIndex(name: 'editions_isbn_idx', columns: {#isbn})
@TableIndex(name: 'editions_deleted_at_idx', columns: {#deletedAt})
@DataClassName('EditionRow')
class Editions extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get isbn => text().nullable()();

  TextColumn get publisher => text()();

  IntColumn get pageCount => integer()();

  TextColumn get language => text()();

  TextColumn get coverPath => text()();

  TextColumn get format => text().withDefault(const Constant('paper'))();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
  ];
}
