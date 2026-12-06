class Collection {
  const Collection({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

class CollectionSummary {
  const CollectionSummary({required this.collection, required this.workCount});

  final Collection collection;
  final int workCount;
}
