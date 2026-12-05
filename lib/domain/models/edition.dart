class EditionDraft {
  const EditionDraft({
    this.isbn,
    required this.publisher,
    required this.pageCount,
    required this.language,
    required this.coverPath,
    this.format = 'paper',
  });

  final String? isbn;
  final String publisher;
  final int pageCount;
  final String language;
  final String coverPath;
  final String format;
}

class Edition {
  const Edition({
    required this.id,
    required this.workId,
    required this.isbn,
    required this.publisher,
    required this.pageCount,
    required this.language,
    required this.coverPath,
    required this.format,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String workId;
  final String? isbn;
  final String publisher;
  final int pageCount;
  final String language;
  final String coverPath;
  final String format;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}
