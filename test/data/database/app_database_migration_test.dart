import 'package:bookshelf/data/database/app_database.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('migrates v1 blank optional values through v5', () async {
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
    await verifier.migrateAndValidate(migratedDatabase, 5);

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
  });

  test('migrates v2 readings with dates unchanged and inferred day precision through v5', () async {
    final schema = await verifier.schemaAt(2);
    final oldDatabase = GeneratedHelper().databaseForVersion(
      schema.newConnection(),
      2,
    );
    final createdAt = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
    final startedAt = DateTime.utc(2026, 6, 2).millisecondsSinceEpoch ~/ 1000;
    final finishedAt = DateTime.utc(2026, 6, 10).millisecondsSinceEpoch ~/ 1000;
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
    await verifier.migrateAndValidate(migratedDatabase, 5);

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
  });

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

  test(
    'migrates v3 work favorites without changing linked data through v5',
    () async {
      final schema = await verifier.schemaAt(3);
      final oldDatabase = GeneratedHelper().databaseForVersion(
        schema.newConnection(),
        3,
      );
      final timestamp = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
      final updatedAt = DateTime.utc(2026, 6, 2).millisecondsSinceEpoch ~/ 1000;
      final finishedAt =
          DateTime.utc(2026, 6, 10).millisecondsSinceEpoch ~/ 1000;
      await oldDatabase.customStatement('''
      INSERT INTO works (id, created_at, updated_at, title, summary)
      VALUES ('work-v3', $timestamp, $updatedAt, 'Existing work', 'Summary')
    ''');
      await oldDatabase.customStatement('''
      INSERT INTO editions (
        id, created_at, updated_at, work_id, isbn, publisher, page_count,
        language, cover_path, format
      )
      VALUES (
        'edition-v3', $timestamp, $updatedAt, 'work-v3', '9780306406157',
        'Publisher', 200, 'fr', 'cover.jpg', 'paper'
      )
    ''');
      await oldDatabase.customStatement('''
      INSERT INTO copies (
        id, created_at, updated_at, edition_id, ownership, purchase_date,
        purchase_price_cents, currency, purchase_place, condition
      )
      VALUES (
        'copy-v3', $timestamp, $updatedAt, 'edition-v3', 'owned', $timestamp,
        1250, 'EUR', 'Bookshop', 'good'
      )
    ''');
      await oldDatabase.customStatement('''
      INSERT INTO readings (
        id, created_at, updated_at, work_id, copy_id, started_at, finished_at,
        finished_precision, status, rating_half_stars
      )
      VALUES (
        'reading-v3', $timestamp, $updatedAt, 'work-v3', 'copy-v3', $timestamp,
        $finishedAt, 'day', 'finished', 8
      )
    ''');
      await oldDatabase.close();

      final migratedDatabase = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(migratedDatabase, 5);

      final migratedWork = await migratedDatabase
          .select(migratedDatabase.works)
          .getSingle();
      final migratedEdition = await migratedDatabase
          .select(migratedDatabase.editions)
          .getSingle();
      final migratedCopy = await migratedDatabase
          .select(migratedDatabase.copies)
          .getSingle();
      final migratedReading = await migratedDatabase
          .select(migratedDatabase.readings)
          .getSingle();
      expect(migratedWork.id, 'work-v3');
      expect(migratedWork.createdAt, DateTime.utc(2026, 6, 1));
      expect(migratedWork.updatedAt, DateTime.utc(2026, 6, 2));
      expect(migratedWork.deletedAt, isNull);
      expect(migratedWork.title, 'Existing work');
      expect(migratedWork.summary, 'Summary');
      expect(migratedWork.isFavorite, isFalse);
      expect(migratedEdition.id, 'edition-v3');
      expect(migratedEdition.createdAt, DateTime.utc(2026, 6, 1));
      expect(migratedEdition.updatedAt, DateTime.utc(2026, 6, 2));
      expect(migratedEdition.deletedAt, isNull);
      expect(migratedEdition.workId, migratedWork.id);
      expect(migratedEdition.isbn, '9780306406157');
      expect(migratedEdition.publisher, 'Publisher');
      expect(migratedEdition.pageCount, 200);
      expect(migratedEdition.language, 'fr');
      expect(migratedEdition.coverPath, 'cover.jpg');
      expect(migratedEdition.format, 'paper');
      expect(migratedCopy.id, 'copy-v3');
      expect(migratedCopy.createdAt, DateTime.utc(2026, 6, 1));
      expect(migratedCopy.updatedAt, DateTime.utc(2026, 6, 2));
      expect(migratedCopy.deletedAt, isNull);
      expect(migratedCopy.editionId, migratedEdition.id);
      expect(migratedCopy.ownership, 'owned');
      expect(migratedCopy.purchaseDate, DateTime.utc(2026, 6, 1));
      expect(migratedCopy.purchasePriceCents, 1250);
      expect(migratedCopy.currency, 'EUR');
      expect(migratedCopy.purchasePlace, 'Bookshop');
      expect(migratedCopy.condition, 'good');
      expect(migratedReading.id, 'reading-v3');
      expect(migratedReading.createdAt, DateTime.utc(2026, 6, 1));
      expect(migratedReading.updatedAt, DateTime.utc(2026, 6, 2));
      expect(migratedReading.deletedAt, isNull);
      expect(migratedReading.workId, migratedWork.id);
      expect(migratedReading.copyId, migratedCopy.id);
      expect(migratedReading.startedAt, DateTime.utc(2026, 6, 1));
      expect(migratedReading.finishedAt, DateTime.utc(2026, 6, 10));
      expect(migratedReading.finishedPrecision, 'day');
      expect(migratedReading.status, 'finished');
      expect(migratedReading.ratingHalfStars, 8);
      expect(
        await migratedDatabase.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );

      await migratedDatabase.close();
    },
  );

  test('v4 works accept favorites and reject invalid boolean values', () async {
    final schema = await verifier.schemaAt(4);
    final database = GeneratedHelper().databaseForVersion(
      schema.newConnection(),
      4,
    );
    final timestamp = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
    await database.customStatement('''
      INSERT INTO works (
        id, created_at, updated_at, title, is_favorite
      )
      VALUES ('favorite-v4', $timestamp, $timestamp, 'Favorite work', 1)
    ''');

    final favorite = await database
        .customSelect("SELECT is_favorite FROM works WHERE id = 'favorite-v4'")
        .getSingle();
    expect(favorite.read<int>('is_favorite'), 1);
    await expectLater(
      database.customStatement('''
        INSERT INTO works (
          id, created_at, updated_at, title, is_favorite
        )
        VALUES ('invalid-v4', $timestamp, $timestamp, 'Invalid favorite', 2)
      '''),
      throwsA(anything),
    );

    await database.close();
  });
  test('migrates v4 data unchanged and creates empty settings table', () async {
    final schema = await verifier.schemaAt(4);
    final oldDatabase = GeneratedHelper().databaseForVersion(
      schema.newConnection(),
      4,
    );
    final timestamp = DateTime.utc(2026, 6, 1).millisecondsSinceEpoch ~/ 1000;
    await oldDatabase.customStatement(
      "INSERT INTO works (id, created_at, updated_at, title) "
      "VALUES ('work-v4', $timestamp, $timestamp, 'Existing')",
    );
    await oldDatabase.close();
    final migrated = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(migrated, 5);
    expect(
      (await migrated.select(migrated.works).getSingle()).title,
      'Existing',
    );
    expect(await migrated.select(migrated.appSettings).get(), isEmpty);
    await migrated.close();
  });

  test('app settings key uniqueness is enforced', () async {
    final database = AppDatabase.forTesting();
    final timestamp = DateTime.utc(2026, 6, 1);
    await database
        .into(database.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: 'same',
            value: 'true',
            createdAt: Value(timestamp),
            updatedAt: Value(timestamp),
          ),
        );
    await expectLater(
      database
          .into(database.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: 'same',
              value: 'false',
              createdAt: Value(timestamp),
              updatedAt: Value(timestamp),
            ),
          ),
      throwsA(anything),
    );
    await database.close();
  });
}
