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
    'migrates v1 blank optional values and validates the v2 schema',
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
      await verifier.migrateAndValidate(migratedDatabase, 2);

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
}
