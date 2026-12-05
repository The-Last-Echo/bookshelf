class CopyDraft {
  const CopyDraft({
    required this.ownership,
    this.purchaseDate,
    this.purchasePriceCents,
    this.currency = 'EUR',
    this.purchasePlace,
    this.condition,
  });

  final String ownership;
  final DateTime? purchaseDate;
  final int? purchasePriceCents;
  final String currency;
  final String? purchasePlace;
  final String? condition;
}

class Copy {
  const Copy({
    required this.id,
    required this.editionId,
    required this.ownership,
    required this.purchaseDate,
    required this.purchasePriceCents,
    required this.currency,
    required this.purchasePlace,
    required this.condition,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String editionId;
  final String ownership;
  final DateTime? purchaseDate;
  final int? purchasePriceCents;
  final String currency;
  final String? purchasePlace;
  final String? condition;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}
