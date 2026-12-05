part of '../app_database.dart';

@TableIndex(name: 'authors_deleted_at_idx', columns: {#deletedAt})
@DataClassName('AuthorRow')
class Authors extends CommonTable {
  TextColumn get name => text()();
}
