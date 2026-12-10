import 'book_metadata.dart';
import 'metadata_lookup_error.dart';

class BookLookupResult {
  const BookLookupResult({this.book, this.failures = const {}});
  final BookMetadata? book;
  final Map<MetadataSourceId, MetadataLookupError> failures;
}

class BookSearchResult {
  const BookSearchResult({required this.books, this.failures = const {}});
  final List<BookMetadata> books;
  final Map<MetadataSourceId, MetadataLookupError> failures;
}
