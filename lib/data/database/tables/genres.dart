part of '../app_database.dart';

@TableIndex(name: 'genres_deleted_at_idx', columns: {#deletedAt})
class Genres extends CommonTable {
  TextColumn get name => text()();
}
