import '../domain/repositories/collection_errors.dart';
import 'strings.dart';

String collectionErrorMessage(Object error) => switch (error) {
  EmptyCollectionNameException() => Strings.collectionNameRequired,
  CollectionNameTooLongException() => Strings.collectionNameTooLong,
  CollectionNameAlreadyUsedException() => Strings.collectionNameAlreadyUsed,
  CollectionNotFoundException() => Strings.collectionNotFound,
  CollectionWorkNotFoundException() => Strings.collectionWorkNotFound,
  CollectionRepositoryException() => Strings.collectionOperationFailed,
  _ => Strings.collectionOperationFailed,
};
