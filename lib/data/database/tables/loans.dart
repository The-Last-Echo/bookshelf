part of '../app_database.dart';

@TableIndex(name: 'loans_deleted_at_idx', columns: {#deletedAt})
@DataClassName('LoanRow')
class Loans extends CommonTable {
  TextColumn get copyId => text()();

  TextColumn get direction => text().customConstraint(
    "NOT NULL CHECK (direction IN ('lent', 'borrowed'))",
  )();

  TextColumn get personName => text()();

  DateTimeColumn get startDate =>
      dateTime().map(const UtcDateTimeConverter())();

  DateTimeColumn get dueDate =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  DateTimeColumn get returnedDate =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (copy_id) REFERENCES copies (id)',
  ];
}
