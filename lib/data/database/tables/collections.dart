part of '../app_database.dart';

@TableIndex(name: 'collections_deleted_at_idx', columns: {#deletedAt})
@DataClassName('CollectionRow')
class Collections extends CommonTable {
  TextColumn get name => text()();
}
