part of '../app_database.dart';

abstract class CommonTable extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  DateTimeColumn get createdAt => dateTime()
      .map(const UtcDateTimeConverter())
      .clientDefault(() => DateTime.now().toUtc())();

  DateTimeColumn get updatedAt => dateTime()
      .map(const UtcDateTimeConverter())
      .clientDefault(() => DateTime.now().toUtc())();

  DateTimeColumn get deletedAt =>
      dateTime().map(const UtcDateTimeConverter()).nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class UtcDateTimeConverter extends TypeConverter<DateTime, DateTime> {
  const UtcDateTimeConverter();

  @override
  DateTime fromSql(DateTime fromDb) => fromDb.toUtc();

  @override
  DateTime toSql(DateTime value) => value.toUtc();
}
