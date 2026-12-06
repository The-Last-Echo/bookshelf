part of '../app_database.dart';

@TableIndex(name: 'works_title_idx', columns: {#title})
@TableIndex(name: 'works_deleted_at_idx', columns: {#deletedAt})
@DataClassName('WorkRow')
class Works extends CommonTable {
  TextColumn get title => text()();

  TextColumn get summary => text().nullable()();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
}
