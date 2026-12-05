part of '../app_database.dart';

@TableIndex(name: 'collection_works_deleted_at_idx', columns: {#deletedAt})
@DataClassName('CollectionWorkRow')
class CollectionWorks extends CommonTable {
  TextColumn get collectionId => text()();

  TextColumn get workId => text()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (collection_id) REFERENCES collections (id)',
    'FOREIGN KEY (work_id) REFERENCES works (id)',
  ];
}
