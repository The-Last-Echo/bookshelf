part of '../app_database.dart';

@TableIndex(name: 'notes_deleted_at_idx', columns: {#deletedAt})
@DataClassName('NoteRow')
class Notes extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get noteText => text().named('text')();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
  ];
}
