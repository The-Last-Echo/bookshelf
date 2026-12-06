import 'dart:convert';

import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/domain/backup/backup_models.dart';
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
      'newer format version': (backup) => backup['format_version'] = 2,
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
        CopiesCompanion.insert(editionId: edition.id, ownership: 'owned'),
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
