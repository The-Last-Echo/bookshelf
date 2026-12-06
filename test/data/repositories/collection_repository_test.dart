import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_collection_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/repositories/collection_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftCollectionRepository repository;
  late DriftWorkRepository workRepository;
  var nextId = 0;
  final now = DateTime.utc(2026, 12, 6, 12);

  setUp(() {
    database = AppDatabase.forTesting();
    nextId = 0;
    repository = DriftCollectionRepository(
      database,
      idGenerator: () => 'generated-${nextId++}',
      clock: () => now,
    );
    workRepository = DriftWorkRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  test('creates a trimmed collection with the injected ID and clock', () async {
    final collection = await repository.createCollection('  À lire  ');

    expect(collection.id, 'generated-0');
    expect(collection.name, 'À lire');
    expect(collection.createdAt, now);
    expect(collection.updatedAt, now);
    expect(await repository.watchCollections().first, hasLength(1));
  });

  test('rejects empty and overlong collection names before writing', () async {
    await expectLater(
      repository.createCollection('  '),
      throwsA(isA<EmptyCollectionNameException>()),
    );
    await expectLater(
      repository.createCollection('x' * 61),
      throwsA(isA<CollectionNameTooLongException>()),
    );
    expect(await database.select(database.collections).get(), isEmpty);
  });

  test('rejects duplicate names ignoring case and accents', () async {
    await repository.createCollection('Été');

    await expectLater(
      repository.createCollection(' ete '),
      throwsA(isA<CollectionNameAlreadyUsedException>()),
    );
    await expectLater(
      repository.createCollection('ÉTÉ'),
      throwsA(isA<CollectionNameAlreadyUsedException>()),
    );
    expect(await database.select(database.collections).get(), hasLength(1));
  });

  test(
    'allows reusing a deleted name but rejects conflicting restoration',
    () async {
      final deleted = await repository.createCollection('Été');
      await repository.deleteCollection(deleted.id);
      final replacement = await repository.createCollection('ete');

      await expectLater(
        repository.restoreCollection(deleted.id),
        throwsA(isA<CollectionNameAlreadyUsedException>()),
      );
      await repository.deleteCollection(replacement.id);
      await repository.restoreCollection(deleted.id);
      expect(await repository.watchCollections().first, hasLength(1));
    },
  );

  test('watches active collections sorted by normalized name', () async {
    await repository.createCollection('Été');
    await repository.createCollection('Alpha');
    await repository.createCollection('Éclair');

    expect(
      (await repository.watchCollections().first).map(
        (summary) => summary.collection.name,
      ),
      ['Alpha', 'Éclair', 'Été'],
    );
  });

  test('renames a collection to its own normalized name', () async {
    final collection = await repository.createCollection('Été');
    final renamed = await repository.renameCollection(collection.id, ' ete ');

    expect(renamed.name, 'ete');
    expect(renamed.updatedAt, now);
    expect(
      repository.renameCollection('missing', 'Other'),
      throwsA(isA<CollectionNotFoundException>()),
    );
  });

  test('soft-deletes and restores a collection', () async {
    final collection = await repository.createCollection('À lire');
    await repository.deleteCollection(collection.id);
    expect(await repository.watchCollections().first, isEmpty);

    await repository.restoreCollection(collection.id);
    expect(
      (await repository.watchCollections().first).single.collection.name,
      'À lire',
    );
    final row = await (database.select(
      database.collections,
    )..where((item) => item.id.equals(collection.id))).getSingle();
    expect(row.deletedAt, isNull);
    expect(row.updatedAt, now);
  });

  test('updates collection and link timestamps on each mutation', () async {
    var time = now;
    final clockedRepository = DriftCollectionRepository(
      database,
      idGenerator: () => 'clocked-${time.millisecondsSinceEpoch}',
      clock: () => time,
    );
    final work = await workRepository.createWork(
      title: 'Une œuvre',
      authors: [],
      genres: [],
      summary: null,
    );
    final collection = await clockedRepository.createCollection('À lire');

    time = time.add(const Duration(seconds: 1));
    await clockedRepository.renameCollection(collection.id, 'Mes livres');
    var row = await (database.select(
      database.collections,
    )..where((item) => item.id.equals(collection.id))).getSingle();
    expect(row.updatedAt, time);

    time = time.add(const Duration(seconds: 1));
    await clockedRepository.setWorkCollections(work.id, {collection.id});
    var link = await database.select(database.collectionWorks).getSingle();
    expect(link.createdAt, time);
    expect(link.updatedAt, time);

    time = time.add(const Duration(seconds: 1));
    await clockedRepository.setWorkCollections(work.id, {});
    link = await database.select(database.collectionWorks).getSingle();
    expect(link.updatedAt, time);

    time = time.add(const Duration(seconds: 1));
    await clockedRepository.deleteCollection(collection.id);
    row = await (database.select(
      database.collections,
    )..where((item) => item.id.equals(collection.id))).getSingle();
    expect(row.updatedAt, time);

    time = time.add(const Duration(seconds: 1));
    await clockedRepository.restoreCollection(collection.id);
    row = await (database.select(
      database.collections,
    )..where((item) => item.id.equals(collection.id))).getSingle();
    expect(row.updatedAt, time);
  });

  test('adds, removes, and reactivates a work link in one operation', () async {
    final work = await workRepository.createWork(
      title: 'Une œuvre',
      authors: [],
      genres: [],
      summary: null,
    );
    final first = await repository.createCollection('Première');
    final second = await repository.createCollection('Seconde');

    await repository.setWorkCollections(work.id, {first.id, second.id});
    expect(
      await repository.watchCollectionsForWork(work.id).first,
      hasLength(2),
    );
    final firstLinkId = (await database.select(database.collectionWorks).get())
        .firstWhere((link) => link.collectionId == first.id)
        .id;

    await repository.setWorkCollections(work.id, {first.id});
    expect(
      await repository.watchCollectionsForWork(work.id).first,
      hasLength(1),
    );
    await repository.setWorkCollections(work.id, {first.id, second.id});
    final links = await database.select(database.collectionWorks).get();
    expect(links, hasLength(2));
    expect(links.where((link) => link.collectionId == second.id), hasLength(1));
    expect(
      links.firstWhere((link) => link.id == firstLinkId).deletedAt,
      isNull,
    );
  });

  test(
    'leaves no partial link changes when a selected ID is invalid',
    () async {
      final work = await workRepository.createWork(
        title: 'Une œuvre',
        authors: [],
        genres: [],
        summary: null,
      );
      final collection = await repository.createCollection('Collection');
      await repository.setWorkCollections(work.id, {collection.id});

      await expectLater(
        repository.setWorkCollections(work.id, {'unknown'}),
        throwsA(isA<CollectionNotFoundException>()),
      );
      expect(
        await repository.watchCollectionsForWork(work.id).first,
        hasLength(1),
      );
      await expectLater(
        repository.setWorkCollections('unknown-work', {}),
        throwsA(isA<CollectionWorkNotFoundException>()),
      );
    },
  );

  test('rolls back all new links when ID generation fails', () async {
    final work = await workRepository.createWork(
      title: 'Une œuvre',
      authors: [],
      genres: [],
      summary: null,
    );
    final first = await repository.createCollection('Première');
    final second = await repository.createCollection('Seconde');
    var calls = 0;
    final failingRepository = DriftCollectionRepository(
      database,
      idGenerator: () {
        calls++;
        if (calls == 2) {
          throw StateError('Link ID generation failed.');
        }
        return 'link-$calls';
      },
      clock: () => now,
    );

    await expectLater(
      failingRepository.setWorkCollections(work.id, {first.id, second.id}),
      throwsA(isA<StateError>()),
    );
    expect(await database.select(database.collectionWorks).get(), isEmpty);
  });

  test(
    'counts only active works and preserves links across work restore',
    () async {
      final work = await workRepository.createWork(
        title: 'Œuvre conservée',
        authors: [],
        genres: [],
        summary: null,
      );
      final collection = await repository.createCollection('Mes livres');
      await repository.setWorkCollections(work.id, {collection.id});

      expect((await repository.watchCollections().first).single.workCount, 1);
      await workRepository.softDeleteWork(work.id);
      expect((await repository.watchCollections().first).single.workCount, 0);
      expect(
        await repository.watchCollectionsForWork(work.id).first,
        hasLength(1),
      );

      await workRepository.restoreWork(work.id);
      expect((await repository.watchCollections().first).single.workCount, 1);
      expect(
        (await repository.watchCollectionsForWork(work.id).first).single.id,
        collection.id,
      );
      expect(
        await database.select(database.collectionWorks).get(),
        hasLength(1),
      );
    },
  );

  test('library item stream refreshes when collection links change', () async {
    final work = await workRepository.createWork(
      title: 'Observed work',
      authors: [],
      genres: [],
      summary: null,
    );
    final collection = await repository.createCollection('À lire');
    final iterator = StreamIterator<List<LibraryItem>>(
      workRepository.watchLibraryItems(),
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.collections, isEmpty);

    await repository.setWorkCollections(work.id, {collection.id});
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.collections.single.id, collection.id);
    await repository.deleteCollection(collection.id);
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.collections, isEmpty);
    await iterator.cancel();
  });
}
