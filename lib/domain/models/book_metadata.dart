enum MetadataSourceId { openLibrary, bnf }

class BookMetadata {
  const BookMetadata({
    required this.title,
    required this.authors,
    required this.subjects,
    required this.source,
    required this.sourceId,
    this.subtitle,
    this.publisher,
    this.year,
    this.pageCount,
    this.language,
    this.isbn13,
    this.isbns = const <String>[],
    this.description,
    this.coverUrl,
    this.attributions = const <MetadataSourceId>[],
  });

  final String title;
  final String? subtitle;
  final List<String> authors;
  final String? publisher;
  final int? year;
  final int? pageCount;
  final String? language;
  final String? isbn13;

  /// ISBNs present on this notice, normalized to ISBN-13 by data sources.
  final List<String> isbns;
  final String? description;
  final List<String> subjects;
  final Uri? coverUrl;
  final MetadataSourceId source;
  final String sourceId;
  final List<MetadataSourceId> attributions;

  bool hasIsbn13(String isbn13) =>
      isbns.contains(isbn13) || this.isbn13 == isbn13;

  BookMetadata merge(BookMetadata other) => BookMetadata(
    title: _prefer(title, other.title)!,
    subtitle: _prefer(subtitle, other.subtitle),
    authors: authors.isNotEmpty ? authors : other.authors,
    publisher: _prefer(publisher, other.publisher),
    year: year ?? other.year,
    pageCount: pageCount ?? other.pageCount,
    language: _prefer(language, other.language),
    isbn13: _prefer(isbn13, other.isbn13),
    isbns: {...isbns, ...other.isbns, ?isbn13, ?other.isbn13}.toList(),
    description: _prefer(description, other.description),
    subjects: subjects.isNotEmpty ? subjects : other.subjects,
    coverUrl: coverUrl ?? other.coverUrl,
    source: source,
    sourceId: sourceId,
    attributions: {
      ...attributions,
      source,
      ...other.attributions,
      other.source,
    }.toList(),
  );

  static String? _prefer(String? first, String? second) =>
      first == null || first.trim().isEmpty ? second : first;
}
