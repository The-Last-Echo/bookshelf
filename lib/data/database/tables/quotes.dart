part of '../app_database.dart';

@TableIndex(name: 'quotes_deleted_at_idx', columns: {#deletedAt})
class Quotes extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get quoteText => text().named('text')();

  IntColumn get page => integer().nullable()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
  ];
}
