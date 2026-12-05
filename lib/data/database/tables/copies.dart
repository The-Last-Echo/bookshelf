part of '../app_database.dart';

@TableIndex(name: 'copies_deleted_at_idx', columns: {#deletedAt})
@DataClassName('CopyRow')
class Copies extends CommonTable {
  TextColumn get editionId => text()();

  TextColumn get ownership => text().customConstraint(
    "NOT NULL CHECK (ownership IN ('owned', 'borrowed'))",
  )();

  DateTimeColumn get purchaseDate =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  IntColumn get purchasePriceCents => integer().nullable()();

  TextColumn get currency => text().withDefault(const Constant('EUR'))();

  TextColumn get purchasePlace => text().nullable()();

  TextColumn get condition => text().nullable()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (edition_id) REFERENCES editions (id)',
  ];
}
