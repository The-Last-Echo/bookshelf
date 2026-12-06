class ReadingProgressEntry {
  const ReadingProgressEntry({
    required this.id,
    required this.readingId,
    required this.recordedAt,
    required this.currentPage,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String readingId;
  final DateTime recordedAt;
  final int currentPage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}
