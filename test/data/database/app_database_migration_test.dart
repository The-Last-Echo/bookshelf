import 'package:bookshelf/data/database/app_database.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test(
    'migrates v1 blank optional values through v2 and validates v3',
    () async {
      final schema = await verifier.schemaAt(1);
      final oldDatabase = GeneratedHelper().databaseForVersion(
        schema.newConnection(),
        1,
      );
      final oldTimestamp =
          DateTime.utc(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
      await oldDatabase.customStatement('''
        INSERT INTO works (id, created_at, updated_at, title, summary)
        VALUES ('work-id', $oldTimestamp, $oldTimestamp, 'Migration test', '')
      ''');
      await oldDatabase.customStatement('''
        INSERT INTO editions (
          id, created_at, updated_at, work_id, publisher, page_count, language,
          cover_path
        )
        VALUES (
          'edition-id', $oldTimestamp, $oldTimestamp, 'work-id', '', 0, '', ''
        )
      ''');
      await oldDatabase.customStatement('''
        INSERT INTO copies (
          id, created_at, updated_at, edition_id, ownership, purchase_date,
          purchase_price_cents, purchase_place, condition
        )
        VALUES (
          'copy-id', $oldTimestamp, $oldTimestamp, 'edition-id', 'owned',
          $oldTimestamp, 0, '', ''
        )
      ''');
      await oldDatabase.close();

      final migratedDatabase = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(migratedDatabase, 3);

      final migratedWork = await migratedDatabase
          .select(migratedDatabase.works)
          .getSingle();
      final migratedEdition = await migratedDatabase
          .select(migratedDatabase.editions)
          .getSingle();
      final migratedCopy = await migratedDatabase
          .select(migratedDatabase.copies)
          .getSingle();
      expect(migratedWork.id, 'work-id');
      expect(migratedWork.summary, isNull);
      expect(migratedEdition.id, 'edition-id');
      expect(migratedEdition.workId, migratedWork.id);
      expect(migratedEdition.publisher, isNull);
      expect(migratedEdition.pageCount, isNull);
      expect(migratedEdition.language, isNull);
      expect(migratedEdition.coverPath, isNull);
      expect(migratedCopy.id, 'copy-id');
      expect(migratedCopy.editionId, migratedEdition.id);
      expect(migratedCopy.purchaseDate, DateTime.utc(2026, 1, 1));
      expect(migratedCopy.purchasePriceCents, 0);
      expect(migratedCopy.purchasePlace, isNull);
      expect(migratedCopy.condition, isNull);
      expect(
        await migratedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );

      await migratedDatabase.close();
    },
  );

  test(
    'migrates v2 readings with dates unchanged and inferred day precision',
    () async {
      final schema = await verifier.schemaAt(2);
      final oldDatabase = GeneratedHelper().databaseForVersion(
        schema.newConnection(),
        2,
      );
      final createdAt = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
      final startedAt = DateTime.utc(2026, 6, 2).millisecondsSinceEpoch ~/ 1000;
      final finishedAt =
          DateTime.utc(2026, 6, 10).millisecondsSinceEpoch ~/ 1000;
      await oldDatabase.customStatement('''
        INSERT INTO works (id, created_at, updated_at, title)
        VALUES ('work-v2', $createdAt, $createdAt, 'Migration test')
      ''');
      await oldDatabase.customStatement('''
        INSERT INTO readings (
          id, created_at, updated_at, work_id, started_at, finished_at, status
        )
        VALUES (
          'finished-v2', $createdAt, $createdAt, 'work-v2', $startedAt,
          $finishedAt, 'finished'
        )
      ''');
      await oldDatabase.customStatement('''
        INSERT INTO readings (
          id, created_at, updated_at, work_id, started_at, status
        )
        VALUES (
          'in-progress-v2', $createdAt, $createdAt, 'work-v2', $startedAt,
          'in_progress'
        )
      ''');
      await oldDatabase.close();

      final migratedDatabase = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(migratedDatabase, 3);

      final migratedReadings = await migratedDatabase
          .select(migratedDatabase.readings)
          .get();
      final finished = migratedReadings.singleWhere(
        (reading) => reading.id == 'finished-v2',
      );
      final inProgress = migratedReadings.singleWhere(
        (reading) => reading.id == 'in-progress-v2',
      );
      expect(finished.startedAt, DateTime.utc(2026, 6, 2));
      expect(finished.finishedAt, DateTime.utc(2026, 6, 10));
      expect(finished.finishedPrecision, 'day');
      expect(inProgress.startedAt, DateTime.utc(2026, 6, 2));
      expect(inProgress.finishedAt, isNull);
      expect(inProgress.finishedPrecision, isNull);
      expect(
        await migratedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );

      await migratedDatabase.close();
    },
  );

  test('v3 readings enforce nullable date and precision constraints', () async {
    final schema = await verifier.schemaAt(3);
    final database = GeneratedHelper().databaseForVersion(
      schema.newConnection(),
      3,
    );
    final timestamp = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
    await database.customStatement('''
      INSERT INTO works (id, created_at, updated_at, title)
      VALUES ('work-v3', $timestamp, $timestamp, 'Constraint test')
    ''');
    await database.customStatement('''
      INSERT INTO readings (
        id, created_at, updated_at, work_id, status
      )
      VALUES ('finished-without-dates', $timestamp, $timestamp, 'work-v3', 'finished')
    ''');

    final invalidRows = [
      ('finish-without-precision', 'NULL', '$timestamp', 'NULL', 'finished'),
      ('precision-without-finish', 'NULL', 'NULL', "'day'", 'finished'),
      ('invalid-precision', 'NULL', '$timestamp', "'unknown'", 'finished'),
      ('in-progress-without-start', 'NULL', 'NULL', 'NULL', 'in_progress'),
    ];
    for (final (id, startedAt, finishedAt, precision, status) in invalidRows) {
      await expectLater(
        database.customStatement('''
          INSERT INTO readings (
            id, created_at, updated_at, work_id, started_at, finished_at,
            finished_precision, status
          )
          VALUES (
            '$id', $timestamp, $timestamp, 'work-v3', $startedAt, $finishedAt,
            $precision, '$status'
          )
        '''),
        throwsA(anything),
      );
    }

    await database.close();
  });
}
