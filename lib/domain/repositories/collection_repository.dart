import '../models/collection.dart';

abstract interface class CollectionRepository {
  Future<Collection> createCollection(String name);

  Future<Collection> renameCollection(String id, String name);

  Future<void> deleteCollection(String id);

  Future<void> restoreCollection(String id);

  Future<void> setWorkCollections(String workId, Set<String> collectionIds);

  Stream<List<CollectionSummary>> watchCollections();

  Stream<List<Collection>> watchCollectionsForWork(String workId);
}
