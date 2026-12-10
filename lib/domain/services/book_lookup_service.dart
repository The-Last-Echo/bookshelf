import '../isbn.dart';
import '../models/book_lookup_result.dart';
import '../models/book_metadata.dart';
import '../models/metadata_lookup_error.dart';
import '../models/online_access_policy.dart';

class BookLookupService {
  BookLookupService({
    required this.openLibrary,
    required this.bnf,
    required this.policy,
    this.cacheCapacity = 50,
  });

  final MetadataSource openLibrary;
  final MetadataSource bnf;
  final OnlineAccessPolicy policy;
  final int cacheCapacity;
  final Map<String, List<BookMetadata>> _cache = {};

  Future<BookLookupResult> lookupByIsbn(String isbn) async {
    final normalized = normalizeIsbn(isbn);
    final preferred =
        normalized.startsWith('9782') || normalized.startsWith('97910')
        ? bnf
        : openLibrary;
    final secondary = identical(preferred, bnf) ? openLibrary : bnf;
    final failures = <MetadataSourceId, MetadataLookupError>{};
    BookMetadata? primaryBook;
    BookMetadata? secondaryBook;
    for (final source in [preferred, secondary]) {
      try {
        final found = await _cached(
          source,
          'isbn:$normalized',
          () => source.lookupByIsbn(normalized),
        );
        if (found.isNotEmpty) {
          if (identical(source, preferred)) {
            primaryBook = found.first;
            continue;
          }
          secondaryBook = found.first;
        }
      } on MetadataLookupError catch (error) {
        failures[source.sourceId] = error;
      } on Exception catch (_) {
        failures[source.sourceId] = const MetadataUnexpectedContent(
          'Erreur inattendue de source.',
        );
      }
    }
    if (primaryBook != null && secondaryBook != null) {
      return BookLookupResult(
        book: primaryBook.merge(secondaryBook),
        failures: failures,
      );
    }
    return BookLookupResult(
      book: primaryBook ?? secondaryBook,
      failures: failures,
    );
  }

  Future<BookSearchResult> search(String text) async {
    final failures = <MetadataSourceId, MetadataLookupError>{};
    final results = <BookMetadata>[];
    final sources = [openLibrary, bnf];
    for (final source in sources) {
      try {
        results.addAll(
          await _cached(
            source,
            'search:${text.trim().toLowerCase()}',
            () => source.search(text),
          ),
        );
      } on MetadataLookupError catch (error) {
        failures[source.sourceId] = error;
      } on Exception catch (_) {
        failures[source.sourceId] = const MetadataUnexpectedContent(
          'Erreur inattendue de source.',
        );
      }
    }
    final deduplicated = <String, BookMetadata>{};
    final withoutIsbn = <BookMetadata>[];
    for (final result in results) {
      final isbn = result.isbn13;
      if (isbn == null || isbn.isEmpty) {
        withoutIsbn.add(result);
      } else if (deduplicated.containsKey(isbn)) {
        deduplicated[isbn] = deduplicated[isbn]!.merge(result);
      } else {
        deduplicated[isbn] = result;
      }
    }
    return BookSearchResult(
      books: [...deduplicated.values, ...withoutIsbn].take(20).toList(),
      failures: failures,
    );
  }

  Future<List<BookMetadata>> _cached(
    MetadataSource source,
    String query,
    Future<List<BookMetadata>> Function() load,
  ) async {
    final enabled = source.sourceId == MetadataSourceId.bnf
        ? policy.canUse('source_bnf_enabled')
        : policy.canUse('source_open_library_enabled');
    if (!enabled) {
      throw OnlineAccessDisabled(
        'La source ${source.sourceId.name} est désactivée.',
      );
    }
    final key = '${source.sourceId.name}:$query';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }
    final result = await load();
    _cache[key] = result;
    while (_cache.length > cacheCapacity) {
      _cache.remove(_cache.keys.first);
    }
    return result;
  }
}
