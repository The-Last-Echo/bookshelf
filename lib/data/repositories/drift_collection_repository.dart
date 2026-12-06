import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/collection.dart';
import '../../domain/models/library_query.dart';
import '../../domain/repositories/collection_errors.dart';
import '../../domain/repositories/collection_repository.dart';
import '../database/app_database.dart';

class DriftCollectionRepository implements CollectionRepository {
  DriftCollectionRepository(
    this._database, {
    String Function()? idGenerator,
    DateTime Function()? clock,
  }) : _idGenerator = idGenerator ?? const Uuid().v4,
       _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  @override
  Future<Collection> createCollection(String name) async {
    final storedName = _validatedName(name);
    return _database.transaction(() async {
      await _ensureNameAvailable(storedName);
      final now = _now();
      final row = await _database
          .into(_database.collections)
          .insertReturning(
            CollectionsCompanion.insert(
              id: Value(_idGenerator()),
              name: storedName,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return _mapCollection(row);
    });
  }

  @override
  Future<Collection> renameCollection(String id, String name) async {
    final storedName = _validatedName(name);
    return _database.transaction(() async {
      final row =
          await (_database.select(_database.collections)..where(
                (collection) =>
                    collection.id.equals(id) & collection.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) {
        throw CollectionNotFoundException(id);
      }
      await _ensureNameAvailable(storedName, exceptId: id);
      final now = _now();
      await (_database.update(
        _database.collections,
      )..where((collection) => collection.id.equals(id))).write(
        CollectionsCompanion(name: Value(storedName), updatedAt: Value(now)),
      );
      return Collection(
        id: row.id,
        name: storedName,
        createdAt: row.createdAt,
        updatedAt: now,
      );
    });
  }

  @override
  Future<void> deleteCollection(String id) async {
    final now = _now();
    final count =
        await (_database.update(_database.collections)..where(
              (collection) =>
                  collection.id.equals(id) & collection.deletedAt.isNull(),
            ))
            .write(
              CollectionsCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );
    if (count == 0) {
      throw CollectionNotFoundException(id);
    }
  }

  @override
  Future<void> restoreCollection(String id) async {
    await _database.transaction(() async {
      final row = await (_database.select(
        _database.collections,
      )..where((collection) => collection.id.equals(id))).getSingleOrNull();
      if (row == null) {
        throw CollectionNotFoundException(id);
      }
      if (row.deletedAt == null) {
        return;
      }
      await _ensureNameAvailable(row.name, exceptId: id);
      final now = _now();
      await (_database.update(
        _database.collections,
      )..where((collection) => collection.id.equals(id))).write(
        CollectionsCompanion(
          deletedAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
    });
  }

  @override
  Future<void> setWorkCollections(
    String workId,
    Set<String> collectionIds,
  ) async {
    await _database.transaction(() async {
      final work =
          await (_database.select(
                _database.works,
              )..where((row) => row.id.equals(workId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (work == null) {
        throw CollectionWorkNotFoundException(workId);
      }

      final activeCollections = await (_database.select(
        _database.collections,
      )..where((collection) => collection.deletedAt.isNull())).get();
      final activeCollectionIds = activeCollections
          .map((item) => item.id)
          .toSet();
      if (!activeCollectionIds.containsAll(collectionIds)) {
        final missingId = collectionIds.firstWhere(
          (id) => !activeCollectionIds.contains(id),
        );
        throw CollectionNotFoundException(missingId);
      }

      final links = await (_database.select(
        _database.collectionWorks,
      )..where((link) => link.workId.equals(workId))).get();
      final now = _now();
      for (final collectionId in activeCollectionIds) {
        final matching = links
            .where((link) => link.collectionId == collectionId)
            .toList();
        final active = matching
            .where((link) => link.deletedAt == null)
            .toList();
        if (collectionIds.contains(collectionId)) {
          if (active.isEmpty) {
            if (matching.isNotEmpty) {
              final link = matching.first;
              await (_database.update(
                _database.collectionWorks,
              )..where((row) => row.id.equals(link.id))).write(
                CollectionWorksCompanion(
                  deletedAt: const Value(null),
                  updatedAt: Value(now),
                ),
              );
            } else {
              await _database
                  .into(_database.collectionWorks)
                  .insert(
                    CollectionWorksCompanion.insert(
                      id: Value(_idGenerator()),
                      collectionId: collectionId,
                      workId: workId,
                      createdAt: Value(now),
                      updatedAt: Value(now),
                    ),
                  );
            }
          }
          for (final duplicate in active.skip(1)) {
            await (_database.update(
              _database.collectionWorks,
            )..where((row) => row.id.equals(duplicate.id))).write(
              CollectionWorksCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );
          }
        } else {
          for (final link in active) {
            await (_database.update(
              _database.collectionWorks,
            )..where((row) => row.id.equals(link.id))).write(
              CollectionWorksCompanion(
                deletedAt: Value(now),
                updatedAt: Value(now),
              ),
            );
          }
        }
      }
    });
  }

  @override
  Stream<List<CollectionSummary>> watchCollections() {
    return _database
        .customSelect(
          'SELECT id FROM collections WHERE deleted_at IS NULL',
          readsFrom: {
            _database.collections,
            _database.collectionWorks,
            _database.works,
          },
        )
        .watch()
        .asyncMap((_) => _loadCollectionSummaries());
  }

  Future<List<CollectionSummary>> _loadCollectionSummaries() async {
    final rows = await (_database.select(
      _database.collections,
    )..where((collection) => collection.deletedAt.isNull())).get();
    final links = await (_database.select(
      _database.collectionWorks,
    )..where((link) => link.deletedAt.isNull())).get();
    final works = await (_database.select(
      _database.works,
    )..where((work) => work.deletedAt.isNull())).get();
    final activeWorkIds = works.map((work) => work.id).toSet();
    final counts = <String, Set<String>>{};
    for (final link in links) {
      if (activeWorkIds.contains(link.workId)) {
        counts.putIfAbsent(link.collectionId, () => {}).add(link.workId);
      }
    }
    final summaries = rows
        .map(
          (row) => CollectionSummary(
            collection: _mapCollection(row),
            workCount: counts[row.id]?.length ?? 0,
          ),
        )
        .toList();
    summaries.sort(
      (left, right) =>
          _compareNames(left.collection.name, right.collection.name),
    );
    return summaries;
  }

  @override
  Stream<List<Collection>> watchCollectionsForWork(String workId) {
    return _database
        .customSelect(
          'SELECT id FROM collection_works WHERE work_id = ? AND deleted_at IS NULL',
          variables: [Variable.withString(workId)],
          readsFrom: {_database.collectionWorks, _database.collections},
        )
        .watch()
        .asyncMap((_) async {
          final links =
              await (_database.select(_database.collectionWorks)..where(
                    (link) =>
                        link.workId.equals(workId) & link.deletedAt.isNull(),
                  ))
                  .get();
          final ids = links.map((link) => link.collectionId).toSet();
          if (ids.isEmpty) {
            return <Collection>[];
          }
          final rows =
              await (_database.select(_database.collections)..where(
                    (collection) =>
                        collection.id.isIn(ids) & collection.deletedAt.isNull(),
                  ))
                  .get();
          final collections = rows.map(_mapCollection).toList();
          collections.sort(
            (left, right) => _compareNames(left.name, right.name),
          );
          return collections;
        });
  }

  Future<void> _ensureNameAvailable(String name, {String? exceptId}) async {
    final rows = await (_database.select(
      _database.collections,
    )..where((collection) => collection.deletedAt.isNull())).get();
    final normalized = normalizeLibrarySearchText(name);
    if (rows.any(
      (row) =>
          row.id != exceptId &&
          normalizeLibrarySearchText(row.name.trim()) == normalized,
    )) {
      throw const CollectionNameAlreadyUsedException();
    }
  }

  String _validatedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const EmptyCollectionNameException();
    }
    if (trimmed.runes.length > 60) {
      throw const CollectionNameTooLongException();
    }
    return trimmed;
  }

  Collection _mapCollection(CollectionRow row) => Collection(
    id: row.id,
    name: row.name,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  DateTime _now() => _clock().toUtc();

  int _compareNames(String left, String right) {
    final normalizedOrder = normalizeLibrarySearchText(left)
        .compareTo(normalizeLibrarySearchText(right));
    return normalizedOrder != 0 ? normalizedOrder : left.compareTo(right);
  }
}
