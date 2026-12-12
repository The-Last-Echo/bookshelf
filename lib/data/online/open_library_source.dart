import 'dart:convert';

import '../../domain/models/book_metadata.dart';
import '../../domain/models/metadata_lookup_error.dart';
import '../../domain/models/online_access_policy.dart';
import '../../domain/isbn.dart';
import 'host_rate_limiter.dart';
import 'http_fetcher.dart';

class OpenLibrarySource implements MetadataSource {
  OpenLibrarySource(this._fetcher, this._limiter, this._policy);
  final HttpFetcher _fetcher;
  final HostRateLimiter _limiter;
  final OnlineAccessPolicy _policy;

  @override
  MetadataSourceId get sourceId => MetadataSourceId.openLibrary;
  static const _hosts = {'openlibrary.org'};

  @override
  Future<List<BookMetadata>> lookupByIsbn(String isbn13) async {
    final normalized = normalizeIsbn(isbn13);
    final books = await _search(
      'https://openlibrary.org/search.json?isbn=$normalized&fields=isbn,title,author_name,publisher,first_publish_year,number_of_pages_median,language,subject,key,cover_i',
      normalized,
    );
    return books.where((book) => book.hasIsbn13(normalized)).toList();
  }

  @override
  Future<List<BookMetadata>> search(String text) => _search(
    'https://openlibrary.org/search.json?q=${Uri.encodeQueryComponent(text)}',
    null,
  );

  Future<List<BookMetadata>> _search(String url, String? isbn13) async {
    if (!_policy.canUse('source_open_library_enabled')) {
      throw const OnlineAccessDisabled('Open Library est désactivée.');
    }
    await _limiter.waitFor('openlibrary.org');
    final response = await _fetcher.get(Uri.parse(url), allowedHosts: _hosts);
    if (response.statusCode == 429) {
      throw const MetadataRateLimited('Open Library limite les requêtes.');
    }
    if (response.statusCode >= 500) {
      throw MetadataServerFailure(
        'Erreur du serveur Open Library.',
        response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MetadataUnexpectedContent(
        'Réponse Open Library inattendue (${response.statusCode}).',
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(response.text);
    } on FormatException {
      throw const MetadataUnreadableResponse('JSON Open Library illisible.');
    }
    if (decoded is! Map<String, dynamic> || decoded['docs'] is! List) {
      throw const MetadataUnexpectedContent(
        'Format JSON Open Library inattendu.',
      );
    }
    return (decoded['docs'] as List)
        .whereType<Map<String, dynamic>>()
        .map((doc) => _metadata(doc, isbn13))
        .whereType<BookMetadata>()
        .toList();
  }

  BookMetadata? _metadata(Map<String, dynamic> doc, String? queriedIsbn) {
    final title = doc['title'];
    if (title is! String || title.trim().isEmpty) return null;
    final isbns = (doc['isbn'] as List? ?? const [])
        .whereType<String>()
        .map(_validIsbn13)
        .whereType<String>()
        .toSet()
        .toList();
    final selectedIsbn = queriedIsbn != null && isbns.contains(queriedIsbn)
        ? queriedIsbn
        : isbns.firstOrNull;
    final coverId = doc['cover_i'];
    final publishers = (doc['publisher'] as List? ?? const [])
        .whereType<String>();
    final authors = (doc['author_name'] as List? ?? const [])
        .whereType<String>()
        .toList();
    final subjects = (doc['subject'] as List? ?? const [])
        .whereType<String>()
        .toList();
    final languages = (doc['language'] as List? ?? const [])
        .whereType<String>();
    final year = doc['first_publish_year'];
    final pages = doc['number_of_pages_median'];
    final key = doc['key'];
    final coverUrl = selectedIsbn == null
        ? (coverId is int
              ? Uri.parse('https://covers.openlibrary.org/b/id/$coverId-M.jpg')
              : null)
        : Uri.parse(
            'https://covers.openlibrary.org/b/isbn/$selectedIsbn-M.jpg?default=false',
          );
    return BookMetadata(
      title: title,
      authors: authors,
      publisher: publishers.firstOrNull,
      year: year is int ? year : null,
      pageCount: pages is int ? pages : null,
      language: languages.firstOrNull,
      isbn13: selectedIsbn,
      isbns: isbns,
      subjects: subjects,
      coverUrl: coverUrl,
      source: sourceId,
      sourceId: key is String ? key : 'isbn:${selectedIsbn ?? title}',
      attributions: const [MetadataSourceId.openLibrary],
    );
  }

  String? _validIsbn13(String value) {
    try {
      return normalizeIsbn(value);
    } on InvalidIsbnException {
      return null;
    }
  }
}
