part of '../app_database.dart';

@TableIndex(name: 'work_authors_deleted_at_idx', columns: {#deletedAt})
@DataClassName('WorkAuthorRow')
class WorkAuthors extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get authorId => text()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
    'FOREIGN KEY (author_id) REFERENCES authors (id)',
  ];
}
