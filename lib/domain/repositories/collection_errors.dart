abstract class CollectionRepositoryException implements Exception {
  const CollectionRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class EmptyCollectionNameException extends CollectionRepositoryException {
  const EmptyCollectionNameException()
    : super('A collection name must not be empty.');
}

final class CollectionNameTooLongException
    extends CollectionRepositoryException {
  const CollectionNameTooLongException()
    : super('A collection name must not exceed 60 characters.');
}

final class CollectionNameAlreadyUsedException
    extends CollectionRepositoryException {
  const CollectionNameAlreadyUsedException()
    : super('A collection with this name already exists.');
}

final class CollectionNotFoundException extends CollectionRepositoryException {
  const CollectionNotFoundException(String id)
    : super('Collection "$id" was not found.');
}

final class CollectionWorkNotFoundException
    extends CollectionRepositoryException {
  const CollectionWorkNotFoundException(String id)
    : super('Work "$id" was not found.');
}
