import 'dart:convert';

import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../database/generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  for (final sourceVersion in [1, 2, 3]) {
    test(
      'migrated v$sourceVersion database exports and restores every table',
      () async {
        final schema = await verifier.schemaAt(sourceVersion);
        final oldDatabase = GeneratedHelper().databaseForVersion(
          schema.newConnection(),
          sourceVersion,
        );
        await _insertRepresentativeRows(oldDatabase, sourceVersion);
        await oldDatabase.close();

        final migratedDatabase = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(migratedDatabase, 5);
        await migratedDatabase
            .into(migratedDatabase.appSettings)
            .insert(
              AppSettingsCompanion.insert(key: 'migration-test', value: 'true'),
            );
        final sourceService = BackupService(
          migratedDatabase,
          clock: () => DateTime.utc(2026, 12, 6, 12),
        );
        final json = await sourceService.exportJson(appVersion: '0.1.0+1');
        final preview = sourceService.inspect(json);
        expect(preview.rowCounts.values, everyElement(1));

        try {
          await sourceService.restoreReplacingAll(json);
          final restoredJson = await sourceService.exportJson(
            appVersion: '0.1.0+1',
          );
          final sourceTables = _rowsByTable(json);
          final restoredTables = _rowsByTable(restoredJson);

          expect(restoredTables.keys, sourceTables.keys);
          for (final table in sourceTables.keys) {
            expect(
              restoredTables[table],
              sourceTables[table],
              reason: 'Différence dans $table après migration v$sourceVersion',
            );
          }
        } finally {
          await migratedDatabase.close();
        }
      },
    );
  }
}

Future<void> _insertRepresentativeRows(
  GeneratedDatabase database,
  int sourceVersion,
) async {
  final timestamp = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
  final ids = {
    'authors': 'author-v$sourceVersion',
    'genres': 'genre-v$sourceVersion',
    'works': 'work-v$sourceVersion',
    'collections': 'collection-v$sourceVersion',
    'editions': 'edition-v$sourceVersion',
    'copies': 'copy-v$sourceVersion',
    'readings': 'reading-v$sourceVersion',
  };
  final rows = <String, Map<String, Object?>>{
    'authors': {'name': 'Maya Angelou'},
    'genres': {'name': 'Historical'},
    'works': {'title': 'Migrated work', 'summary': ''},
    'collections': {'name': 'Migration collection'},
    'editions': {
      'work_id': ids['works'],
      'isbn': '9780306406157',
      'publisher': '',
      'page_count': 0,
      'language': '',
      'cover_path': '',
      'format': 'paper',
    },
    'copies': {
      'edition_id': ids['editions'],
      'ownership': 'owned',
      'purchase_date': timestamp,
      'purchase_price_cents': 0,
      'currency': 'EUR',
      'purchase_place': '',
      'condition': '',
    },
    'readings': {
      'work_id': ids['works'],
      'copy_id': ids['copies'],
      'started_at': timestamp,
      'finished_at': timestamp + 86400,
      'finished_precision': 'day',
      'status': 'finished',
      'rating_half_stars': 8,
    },
    'reading_progress': {
      'reading_id': ids['readings'],
      'recorded_at': timestamp,
      'current_page': 32,
    },
    'loans': {
      'copy_id': ids['copies'],
      'direction': 'lent',
      'person_name': 'Alex',
      'start_date': timestamp,
      'due_date': timestamp + 604800,
      'returned_date': null,
    },
    'quotes': {'work_id': ids['works'], 'text': 'A quotation', 'page': 12},
    'notes': {'work_id': ids['works'], 'text': 'A note'},
    'work_authors': {'work_id': ids['works'], 'author_id': ids['authors']},
    'work_genres': {'work_id': ids['works'], 'genre_id': ids['genres']},
    'collection_works': {
      'collection_id': ids['collections'],
      'work_id': ids['works'],
    },
  };

  for (final entry in rows.entries) {
    final columns = await database
        .customSelect('PRAGMA table_info("${entry.key}")')
        .get();
    final availableColumns = {
      for (final column in columns) column.read<String>('name'),
    };
    final values = <String, Object?>{
      'id': ids[entry.key] ?? '${entry.key}-v$sourceVersion',
      'created_at': timestamp,
      'updated_at': timestamp,
      'deleted_at': entry.key == 'collection_works' ? timestamp : null,
      ...entry.value,
    };
    final selected = values.entries
        .where((value) => availableColumns.contains(value.key))
        .toList();
    await database.customStatement(
      'INSERT INTO "${entry.key}" '
      '(${selected.map((value) => '"${value.key}"').join(', ')}) '
      'VALUES (${List.filled(selected.length, '?').join(', ')})',
      selected.map((value) => value.value).toList(),
    );
  }
}

Map<String, List<Map<String, dynamic>>> _rowsByTable(String json) {
  final root = jsonDecode(json) as Map<String, dynamic>;
  final tables = (root['tables'] as List).cast<Map<String, dynamic>>();
  return {
    for (final table in tables)
      table['name'] as String: (table['rows'] as List)
          .cast<Map<String, dynamic>>(),
  };
}
