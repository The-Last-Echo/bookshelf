import 'dart:convert';
import 'dart:io';

import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_collection_repository.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/backup/backup_models.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exportedAt = DateTime.utc(2026, 12, 6, 12);
  late AppDatabase database;
  late BackupService service;

  setUp(() {
    database = AppDatabase.forTesting();
    service = BackupService(database, clock: () => exportedAt);
  });

  tearDown(() async {
    await database.close();
  });

  test('every database table is covered by the backup', () {
    final actualTables = database.allTables
        .map((table) => table.actualTableName)
        .toSet();
    final exportedTables = _backupTableNames;
    expect(
      exportedTables,
      containsAll(actualTables),
      reason: 'Toute nouvelle table doit mettre à jour la sauvegarde.',
    );
    expect(
      actualTables,
      containsAll(exportedTables),
      reason: 'Toute table obsolète doit être retirée de la sauvegarde.',
    );
  });

  test('exports format v2 with application settings', () async {
    await database
        .into(database.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: 'source_bnf_enabled',
            value: 'false',
          ),
        );
    final root = jsonDecode(
      await service.exportJson(appVersion: '1'),
    ) as Map<String, dynamic>;
    expect(root['format_version'], 2);
    expect(
      _rowsByTable(jsonEncode(root))['app_settings']!.single['value'],
      'false',
    );
  });

  test('imports a minimal v1 backup without app settings', () async {
    final json = await File('test/fixtures/backup/minimal_v1.json')
        .readAsString();
    expect(service.inspect(json).formatVersion, 1);
    await service.restoreReplacingAll(json);
    expect(await database.select(database.appSettings).get(), isEmpty);
  });

  test(
    'restoration disables online lookup and restores other settings',
    () async {
      final backup = jsonDecode(
        await service.exportJson(appVersion: '1'),
      ) as Map<String, dynamic>;
      _rows(backup, 'app_settings').add({
        'id': 'setting-online',
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-01-01T00:00:00Z',
        'deleted_at': null,
        'key': 'online_lookup_enabled',
        'value': 'true',
      });
      _rows(backup, 'app_settings').add({
        'id': 'setting-bnf',
        'created_at': '2026-01-01T00:00:00Z',
        'updated_at': '2026-01-01T00:00:00Z',
        'deleted_at': null,
        'key': 'source_bnf_enabled',
        'value': 'false',
      });
      final result = await service.restoreReplacingAll(jsonEncode(backup));
      final settings = await database.select(database.appSettings).get();
      expect(
        settings.singleWhere((row) => row.key == 'online_lookup_enabled').value,
        'false',
      );
      expect(
        settings.singleWhere((row) => row.key == 'source_bnf_enabled').value,
        'false',
      );
      expect(result.networkWasEnabled, isTrue);
    },
  );

  test(
    'exports progress recorded by the real repository with the local clock',
    () async {
      final localNow = DateTime(2026, 12, 6, 14, 37, 12);
      var clockCalls = 0;
      DateTime clock() {
        final instant = localNow.add(Duration(seconds: clockCalls));
        clockCalls++;
        return instant;
      }

      final repository = DriftReadingRepository(database, clock: clock);
      final expectedInstants = <DateTime>[];
      for (var index = 0; index < 7; index++) {
        final work = await database
            .into(database.works)
            .insertReturning(
              WorksCompanion.insert(title: 'Local clock $index'),
            );
        final reading = await repository.startReading(
          work.id,
          DateTime(localNow.year, localNow.month, localNow.day),
        );
        expectedInstants.add(clock().toUtc());
        // recordProgress uses the next clock value; keep the expectation in
        // lockstep with the repository's injected clock.
        clockCalls--;
        await repository.recordProgress(reading.id, 12);
      }

      final rawRows = await database.customSelect('''
          SELECT typeof(progress.recorded_at) AS stored_type,
                 progress.recorded_at,
                 typeof(progress.created_at) AS audit_type,
                 progress.created_at,
                 typeof(reading.started_at) AS calendar_type,
                 reading.started_at AS calendar_date
          FROM reading_progress progress
          JOIN readings reading ON reading.id = progress.reading_id
        ''').get();
      expect(rawRows, hasLength(7));
      for (final raw in rawRows) {
        expect(raw.read<String>('stored_type'), 'integer');
        expect(raw.read<String>('audit_type'), 'integer');
        expect(raw.read<String>('calendar_type'), 'integer');
        expect(raw.read<int>('calendar_date') % 86400, 0);
        expect(
          raw.read<int>('recorded_at'),
          raw.read<int>('created_at'),
          reason: 'Les deux valeurs sont stockées en secondes Unix.',
        );
        expect(raw.read<int>('recorded_at'), inInclusiveRange(1e9, 1e10));
      }

      final json = await service.exportJson(appVersion: '1');
      expect(() => service.inspect(json), returnsNormally);
      final preview = service.inspect(json);
      expect(preview.warnings, isEmpty);
      final progressRows = _rowsByTable(json)['reading_progress']!;
      expect(progressRows, hasLength(7));
      for (var index = 0; index < progressRows.length; index++) {
        final recordedAt = progressRows[index]['recorded_at'] as String;
        expect(recordedAt, endsWith('Z'));
        expect(recordedAt, expectedInstants[index].toIso8601String());
        final exportedInstant = DateTime.parse(recordedAt);
        expect(exportedInstant.isUtc, isTrue);
        expect(
          DateTime.utc(
                exportedInstant.year,
                exportedInstant.month,
                exportedInstant.day,
              ) !=
              exportedInstant,
          isTrue,
          reason: 'L’instant ne doit pas être à minuit UTC.',
        );
      }
    },
  );

  test('exports every Drift date column as an ISO-8601 UTC string', () async {
    await _insertRichLibrary(database);
    await database
        .into(database.appSettings)
        .insert(AppSettingsCompanion.insert(key: 'date-test', value: 'true'));
    final root = jsonDecode(
      await service.exportJson(appVersion: '1'),
    ) as Map<String, dynamic>;
    final exported = {
      for (final table in (root['tables'] as List).cast<Map<String, dynamic>>())
        table['name'] as String: (table['rows'] as List)
            .cast<Map<String, dynamic>>(),
    };
    final unexercisedColumns = <String>[];
    var deletedAtExercised = false;

    for (final table in database.allTables) {
      final rows = exported[table.actualTableName]!;
      for (final column in table.$columns.where(
        (column) => column.type == DriftSqlType.dateTime,
      )) {
        final qualifiedColumn = '${table.actualTableName}.${column.name}';
        var hasNonNullValue = false;
        for (final row in rows) {
          expect(
            row,
            contains(column.name),
            reason: '$qualifiedColumn doit être couvert.',
          );
          final value = row[column.name];
          if (value == null) continue;
          hasNonNullValue = true;
          expect(
            value,
            isA<String>(),
            reason: '$qualifiedColumn doit être une chaîne ISO-8601.',
          );
          expect(
            value,
            endsWith('Z'),
            reason: '$qualifiedColumn doit être UTC.',
          );
          expect(DateTime.parse(value as String).isUtc, isTrue);
        }
        if (column.name == 'deleted_at') {
          deletedAtExercised = deletedAtExercised || hasNonNullValue;
        } else if (!hasNonNullValue) {
          unexercisedColumns.add(qualifiedColumn);
        }
      }
    }
    expect(
      unexercisedColumns,
      isEmpty,
      reason:
          'Colonnes de date sans valeur non nulle : '
          '${unexercisedColumns.join(', ')}',
    );
    expect(deletedAtExercised, isTrue, reason: 'deleted_at doit être exercée.');
  });

  test(
    'round-trips records written by the real repositories and local clock',
    () async {
      final now = DateTime.now();
      expect(now.isUtc, isFalse);
      final today = DateTime(now.year, now.month, now.day);
      final works = DriftWorkRepository(database);
      final work = await works.createWork(
        title: 'Repository export',
        authors: ['Export author'],
        genres: ['Export genre'],
        summary: 'Written through repositories',
        edition: const EditionDraft(pageCount: 80),
        copy: CopyDraft(purchaseDate: today),
      );
      await works.setFavorite(work.id, true);
      final copy = await (database.select(
        database.copies,
      )..where((row) => row.deletedAt.isNull())).getSingle();
      await DriftLoanRepository(
        database,
      ).lendCopy(copy.id, 'Reader', today, today.add(const Duration(days: 7)));
      final collectionRepository = DriftCollectionRepository(database);
      final collection = await collectionRepository.createCollection('Shelf');
      await collectionRepository.setWorkCollections(work.id, {collection.id});
      final readingRepository = DriftReadingRepository(database);
      final reading = await readingRepository.startReading(work.id, today);
      await readingRepository.recordProgress(reading.id, 12);

      final beforeJson = await service.exportJson(appVersion: '1');
      service.inspect(beforeJson);
      final beforeTables = _rowsByTable(beforeJson);
      await service.restoreReplacingAll(beforeJson);
      final afterTables = _rowsByTable(
        await service.exportJson(appVersion: '1'),
      );
      expect(afterTables.keys, beforeTables.keys);
      for (final table in beforeTables.keys) {
        expect(
          afterTables[table],
          beforeTables[table],
          reason: 'Différence après aller-retour dans $table.',
        );
      }
    },
  );

  test('round-trips every table and all rich library data', () async {
    await _insertRichLibrary(database);
    final before = await _snapshot(database);
    final json = await service.exportJson(appVersion: '1.2.3');
    final preview = service.inspect(json);

    await service.restoreReplacingAll(json);

    expect(await _snapshot(database), before);
    final foreignKeys = await database
        .customSelect('PRAGMA foreign_keys')
        .getSingle();
    expect(foreignKeys.read<int>('foreign_keys'), 1);
    expect(preview.rowCounts.keys.toSet(), _backupTableNames);
    expect(preview.rowCounts['works'], 1);
    expect(preview.rowCounts['readings'], 5);
  });

  test('replacing restore discards the previous database contents', () async {
    final backup = jsonDecode(
      await service.exportJson(appVersion: '1'),
    ) as Map<String, dynamic>;
    _rows(backup, 'works').add(_workRow(id: 'from-backup', title: 'Imported'));
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Old library'));

    await service.restoreReplacingAll(jsonEncode(backup));

    final works = await database.select(database.works).get();
    expect(works.map((work) => work.title), ['Imported']);
    expect(works.single.id, 'from-backup');
  });

  test('exports are deterministic for the same database state', () async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Stable'));

    var clockValue = exportedAt;
    final advancingClockService = BackupService(
      database,
      clock: () => clockValue,
    );
    final first = jsonDecode(
      await advancingClockService.exportJson(appVersion: '1.0'),
    ) as Map<String, dynamic>;
    clockValue = clockValue.add(const Duration(seconds: 1));
    final second = jsonDecode(
      await advancingClockService.exportJson(appVersion: '1.0'),
    ) as Map<String, dynamic>;

    expect(first.remove('exported_at'), isNot(second.remove('exported_at')));
    expect(first, second);
  });

  test('unknown tables and fields are ignored with warnings', () async {
    final backup = jsonDecode(
      await service.exportJson(appVersion: '1'),
    ) as Map<String, dynamic>;
    _rows(backup, 'works').add(_workRow(id: 'known'));
    _rows(backup, 'works').single['future_column'] = 'future';
    backup['future_root'] = true;
    (backup['tables'] as List).add({
      'name': 'future_table',
      'rows': [
        {'id': 'future'},
      ],
    });

    final preview = service.inspect(jsonEncode(backup));

    expect(
      preview.warnings,
      contains('Champ inconnu ignoré : works.future_column'),
    );
    expect(preview.warnings, contains('Champ inconnu ignoré : future_root'));
    expect(preview.warnings, contains('Table inconnue ignorée : future_table'));
    await service.restoreReplacingAll(jsonEncode(backup));
    expect((await database.select(database.works).get()).single.id, 'known');
  });

  test('empty database export restores successfully', () async {
    final json = await service.exportJson(appVersion: '0.1.0');

    final result = await service.restoreReplacingAll(json);

    expect(result.rowCounts.values, everyElement(0));
    expect(await _snapshot(database), isEmpty);
  });

  test(
    'a database constraint failure rolls back the full replacement',
    () async {
      await database
          .into(database.works)
          .insert(WorksCompanion.insert(title: 'Original'));
      final backup = jsonDecode(
        await service.exportJson(appVersion: '1'),
      ) as Map<String, dynamic>;
      _rows(backup, 'works').add(_workRow(id: 'failure', title: 'Failure'));
      await database.customStatement('''
      CREATE TRIGGER reject_backup_work BEFORE INSERT ON works
      WHEN NEW.id = 'failure'
      BEGIN SELECT RAISE(ABORT, 'injected restore failure'); END
    ''');

      await expectLater(
        service.restoreReplacingAll(jsonEncode(backup)),
        throwsA(
          isA<BackupException>().having(
            (error) => error.kind,
            'kind',
            BackupErrorKind.restoreFailed,
          ),
        ),
      );

      expect(
        (await database.select(database.works).get()).map((work) => work.title),
        ['Original'],
      );
    },
  );

  test('round-trips 2000 works with editions, copies and readings', () async {
    final backup = jsonDecode(
      await service.exportJson(appVersion: '1'),
    ) as Map<String, dynamic>;
    final authors = <Map<String, Object?>>[];
    final editions = <Map<String, Object?>>[];
    final copies = <Map<String, Object?>>[];
    final readings = <Map<String, Object?>>[];
    for (var index = 0; index < 2000; index++) {
      final workId = 'work-$index';
      final editionId = 'edition-$index';
      final copyId = 'copy-$index';
      final readingId = 'reading-$index';
      _rows(backup, 'works').add(_workRow(id: workId, title: 'Work $index'));
      editions.add(_editionRow(id: editionId, workId: workId));
      copies.add(_copyRow(id: copyId, editionId: editionId));
      readings.add(_readingRow(id: readingId, workId: workId, copyId: copyId));
      if (index == 0) authors.add(_authorRow(id: 'author-0'));
    }
    _rows(backup, 'editions').addAll(editions);
    _rows(backup, 'copies').addAll(copies);
    _rows(backup, 'readings').addAll(readings);
    _rows(backup, 'authors').addAll(authors);
    final json = jsonEncode(backup);

    await service.restoreReplacingAll(json);
    final afterImport = await _snapshot(database);
    final exported = await service.exportJson(appVersion: '1');
    await database.transaction(() async {
      for (final table in database.allTables.toList().reversed) {
        await database.customStatement(
          'DELETE FROM "${table.actualTableName}"',
        );
      }
    });
    await service.restoreReplacingAll(exported);

    expect(await _snapshot(database), afterImport);
    expect((await database.select(database.works).get()), hasLength(2000));
    expect((await database.select(database.readings).get()), hasLength(2000));
  });

  group('validation rejects without writing', () {
    final invalidCases = <String, void Function(Map<String, dynamic>)>{
      'invalid JSON': (_) {},
      'unknown format': (backup) => backup['format'] = 'other',
      'newer format version': (backup) => backup['format_version'] = 3,
      'missing table': (backup) => (backup['tables'] as List)
          .cast<Map<String, dynamic>>()
          .removeWhere((table) => table['name'] == 'authors'),
      'missing required field': (backup) {
        _rows(backup, 'works').add(_workRow()..remove('title'));
      },
      'invalid type': (backup) {
        _rows(backup, 'works').add(_workRow()..['title'] = 42);
      },
      'invalid date': (backup) {
        _rows(
          backup,
          'works',
        ).add(_workRow()..['created_at'] = '2026-02-30T00:00:00Z');
      },
      'non-UTC date': (backup) {
        _rows(
          backup,
          'works',
        ).add(_workRow()..['created_at'] = '2026-01-01T00:00:00+01:00');
      },
      'duplicate identifier': (backup) {
        _rows(backup, 'works')
          ..add(_workRow(id: 'duplicate'))
          ..add(_workRow(id: 'duplicate'));
      },
      'invalid ownership': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'editions').add(_editionRow(id: 'edition'));
        _rows(backup, 'copies').add(
          _copyRow(id: 'copy', editionId: 'edition')..['ownership'] = 'unknown',
        );
      },
      'invalid loan direction': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'editions').add(_editionRow(id: 'edition'));
        _rows(backup, 'copies').add(_copyRow(id: 'copy', editionId: 'edition'));
        _rows(
          backup,
          'loans',
        ).add(_loanRow(copyId: 'copy')..['direction'] = 'unknown');
      },
      'invalid reading status': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'readings').add(_readingRow(status: 'unknown'));
      },
      'invalid date precision': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'readings').add(
          _readingRow(status: 'finished', finishedAt: '2026-01-01T00:00:00Z')
            ..['finished_precision'] = 'unknown',
        );
      },
      'rating outside 1 to 10': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(
          backup,
          'readings',
        ).add(_readingRow()..['rating_half_stars'] = 11);
      },
      'missing foreign key': (backup) {
        _rows(backup, 'editions').add(_editionRow(workId: 'missing-work'));
      },
      'finished date without precision': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'readings').add(
          _readingRow(status: 'finished')
            ..['finished_at'] = '2026-01-01T00:00:00Z',
        );
      },
      'in-progress reading without start date': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'readings').add(_readingRow()..['started_at'] = null);
      },
      'start after finished day': (backup) {
        _rows(backup, 'works').add(_workRow());
        _rows(backup, 'readings').add(
          _readingRow(
            status: 'finished',
            startedAt: '2026-01-02T00:00:00Z',
            finishedAt: '2026-01-01T00:00:00Z',
          ),
        );
      },
    };

    for (final entry in invalidCases.entries) {
      test(entry.key, () async {
        await database
            .into(database.works)
            .insert(WorksCompanion.insert(title: 'Untouched'));
        final backup = jsonDecode(
          await service.exportJson(appVersion: '1'),
        ) as Map<String, dynamic>;
        if (entry.key == 'invalid JSON') {
          await expectLater(
            service.restoreReplacingAll('{invalid'),
            throwsA(
              isA<BackupException>().having(
                (error) => error.kind,
                'kind',
                BackupErrorKind.invalidJson,
              ),
            ),
          );
        } else {
          entry.value(backup);
          final expectedKind = entry.key == 'unknown format'
              ? BackupErrorKind.unknownFormat
              : entry.key == 'newer format version'
              ? BackupErrorKind.newerFormatVersion
              : BackupErrorKind.validation;
          await expectLater(
            service.restoreReplacingAll(jsonEncode(backup)),
            throwsA(
              isA<BackupException>().having(
                (error) => error.kind,
                'kind',
                expectedKind,
              ),
            ),
          );
        }
        expect(
          (await database.select(database.works).get()).map(
            (work) => work.title,
          ),
          ['Untouched'],
          reason: 'Une erreur d’inspection ne doit écrire aucune ligne.',
        );
      });
    }

    test('file over 50 MiB', () async {
      await database
          .into(database.works)
          .insert(WorksCompanion.insert(title: 'Untouched'));
      final hugeJson = ' ' * (50 * 1024 * 1024 + 1);

      await expectLater(
        service.restoreReplacingAll(hugeJson),
        throwsA(
          isA<BackupException>().having(
            (error) => error.kind,
            'kind',
            BackupErrorKind.tooLarge,
          ),
        ),
      );
      expect(
        (await database.select(database.works).get()).single.title,
        'Untouched',
      );
    });

    test('keeps only the first 20 validation problems', () async {
      final backup = jsonDecode(
        await service.exportJson(appVersion: '1'),
      ) as Map<String, dynamic>;
      for (var index = 0; index < 25; index++) {
        _rows(
          backup,
          'works',
        ).add(_workRow(id: 'invalid-$index')..remove('title'));
      }

      await expectLater(
        () => service.inspect(jsonEncode(backup)),
        throwsA(
          isA<BackupException>().having(
            (error) => error.problems.length,
            'number of problems',
            20,
          ),
        ),
      );
    });
  });
}

Set<String> get _backupTableNames => {
  'authors',
  'genres',
  'works',
  'collections',
  'editions',
  'copies',
  'readings',
  'reading_progress',
  'loans',
  'quotes',
  'notes',
  'work_authors',
  'work_genres',
  'collection_works',
  'app_settings',
};

List<Map<String, dynamic>> _rows(Map<String, dynamic> backup, String name) {
  final table = (backup['tables'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((table) => table['name'] == name);
  return (table['rows'] as List).cast<Map<String, dynamic>>();
}

Map<String, Object?> _baseRow({required String id}) => {
  'id': id,
  'created_at': '2026-01-01T00:00:00Z',
  'updated_at': '2026-01-01T00:00:00Z',
  'deleted_at': null,
};

Map<String, Object?> _workRow({String id = 'work', String title = 'Work'}) => {
  ..._baseRow(id: id),
  'title': title,
  'summary': null,
  'is_favorite': false,
};

Map<String, Object?> _authorRow({String id = 'author'}) => {
  ..._baseRow(id: id),
  'name': 'Author',
};

Map<String, Object?> _editionRow({
  String id = 'edition',
  String workId = 'work',
}) => {
  ..._baseRow(id: id),
  'work_id': workId,
  'isbn': null,
  'publisher': null,
  'page_count': null,
  'language': null,
  'cover_path': null,
  'format': 'paper',
};

Map<String, Object?> _copyRow({
  String id = 'copy',
  String editionId = 'edition',
}) => {
  ..._baseRow(id: id),
  'edition_id': editionId,
  'ownership': 'owned',
  'purchase_date': null,
  'purchase_price_cents': null,
  'currency': 'EUR',
  'purchase_place': null,
  'condition': null,
};

Map<String, Object?> _readingRow({
  String id = 'reading',
  String workId = 'work',
  String? copyId,
  String status = 'in_progress',
  String? startedAt = '2026-01-01T00:00:00Z',
  String? finishedAt,
}) => {
  ..._baseRow(id: id),
  'work_id': workId,
  'copy_id': copyId,
  'started_at': startedAt,
  'finished_at': finishedAt,
  'finished_precision': finishedAt == null ? null : 'day',
  'status': status,
  'rating_half_stars': null,
};

Map<String, Object?> _loanRow({String copyId = 'copy'}) => {
  ..._baseRow(id: 'loan'),
  'copy_id': copyId,
  'direction': 'borrowed',
  'person_name': 'Person',
  'start_date': '2026-01-01T00:00:00Z',
  'due_date': null,
  'returned_date': null,
};

Future<void> _insertRichLibrary(AppDatabase database) async {
  final author = await database
      .into(database.authors)
      .insertReturning(AuthorsCompanion.insert(name: 'Author'));
  final genre = await database
      .into(database.genres)
      .insertReturning(GenresCompanion.insert(name: 'Fantasy'));
  final work = await database
      .into(database.works)
      .insertReturning(
        WorksCompanion.insert(
          title: 'Rich work',
          summary: const Value('Summary'),
          isFavorite: const Value(true),
        ),
      );
  final collection = await database
      .into(database.collections)
      .insertReturning(CollectionsCompanion.insert(name: 'Collection'));
  final edition = await database
      .into(database.editions)
      .insertReturning(
        EditionsCompanion.insert(
          workId: work.id,
          isbn: const Value('9780000000000'),
          publisher: const Value('Publisher'),
          pageCount: const Value(300),
          language: const Value('fr'),
          coverPath: const Value('cover.jpg'),
        ),
      );
  final ownedCopy = await database
      .into(database.copies)
      .insertReturning(
        CopiesCompanion.insert(
          editionId: edition.id,
          ownership: 'owned',
          purchaseDate: Value(DateTime.utc(2025, 12, 15)),
        ),
      );
  final borrowedCopy = await database
      .into(database.copies)
      .insertReturning(
        CopiesCompanion.insert(editionId: edition.id, ownership: 'borrowed'),
      );
  final inProgress = await database
      .into(database.readings)
      .insertReturning(
        ReadingsCompanion.insert(
          workId: work.id,
          copyId: Value(ownedCopy.id),
          startedAt: Value(DateTime.utc(2026, 1, 1)),
          status: 'in_progress',
        ),
      );
  await database
      .into(database.readings)
      .insert(
        ReadingsCompanion.insert(
          workId: work.id,
          startedAt: const Value.absent(),
          finishedAt: Value(DateTime.utc(2026, 2, 1)),
          finishedPrecision: const Value('day'),
          status: 'finished',
          ratingHalfStars: const Value(9),
        ),
      );
  await database
      .into(database.readings)
      .insert(
        ReadingsCompanion.insert(
          workId: work.id,
          startedAt: Value(DateTime.utc(2026, 2, 1)),
          finishedAt: Value(DateTime.utc(2026, 3, 1)),
          finishedPrecision: const Value('month'),
          status: 'finished',
        ),
      );
  await database
      .into(database.readings)
      .insert(
        ReadingsCompanion.insert(
          workId: work.id,
          startedAt: Value(DateTime.utc(2026, 3, 1)),
          finishedAt: Value(DateTime.utc(2026, 1, 1)),
          finishedPrecision: const Value('year'),
          status: 'finished',
        ),
      );
  final abandoned = await database
      .into(database.readings)
      .insertReturning(
        ReadingsCompanion.insert(
          workId: work.id,
          startedAt: Value(DateTime.utc(2026, 4, 1)),
          status: 'abandoned',
        ),
      );
  await database
      .into(database.readingProgress)
      .insert(
        ReadingProgressCompanion.insert(
          readingId: inProgress.id,
          recordedAt: DateTime.utc(2026, 1, 2),
          currentPage: 45,
        ),
      );
  await database
      .into(database.loans)
      .insert(
        LoansCompanion.insert(
          copyId: ownedCopy.id,
          direction: 'lent',
          personName: 'Borrower',
          startDate: DateTime.utc(2026, 1, 2),
          dueDate: Value(DateTime.utc(2026, 1, 9)),
          returnedDate: Value(DateTime.utc(2026, 1, 9)),
        ),
      );
  await database
      .into(database.loans)
      .insert(
        LoansCompanion.insert(
          copyId: borrowedCopy.id,
          direction: 'borrowed',
          personName: 'Lender',
          startDate: DateTime.utc(2026, 2, 2),
          dueDate: Value(DateTime.utc(2026, 2, 9)),
        ),
      );
  await database
      .into(database.quotes)
      .insert(QuotesCompanion.insert(workId: work.id, quoteText: 'A quote'));
  await database
      .into(database.notes)
      .insert(NotesCompanion.insert(workId: work.id, noteText: 'A note'));
  await database
      .into(database.workAuthors)
      .insert(
        WorkAuthorsCompanion.insert(workId: work.id, authorId: author.id),
      );
  await database
      .into(database.workGenres)
      .insert(WorkGenresCompanion.insert(workId: work.id, genreId: genre.id));
  await database
      .into(database.collectionWorks)
      .insert(
        CollectionWorksCompanion.insert(
          collectionId: collection.id,
          workId: work.id,
        ),
      );

  await (database.update(database.works)
        ..where((row) => row.id.equals(work.id)))
      .write(WorksCompanion(deletedAt: Value(DateTime.utc(2026, 5, 1))));
  await (database.update(database.readings)
        ..where((row) => row.id.equals(abandoned.id)))
      .write(ReadingsCompanion(deletedAt: Value(DateTime.utc(2026, 5, 2))));
}

Future<List<Map<String, Object?>>> _snapshot(AppDatabase database) async {
  final snapshots = <Map<String, Object?>>[];
  for (final table in database.allTables) {
    final rows = await database
        .customSelect('SELECT * FROM "${table.actualTableName}" ORDER BY id')
        .get();
    snapshots.addAll(
      rows.map((row) => {'table': table.actualTableName, 'row': row.data}),
    );
  }
  return snapshots;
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
