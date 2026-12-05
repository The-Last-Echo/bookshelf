enum PriceErrorKind { invalid, negative }

class InvalidPriceException implements Exception {
  const InvalidPriceException(this.value, this.kind);

  final String value;
  final PriceErrorKind kind;

  @override
  String toString() => 'Invalid price: $value ($kind)';
}

int parsePriceToCents(String text) {
  final value = text.trim();
  if (value.startsWith('-')) {
    throw InvalidPriceException(text, PriceErrorKind.negative);
  }

  final match = RegExp(r'^(\d+)(?:[,.](\d{1,2}))?$').firstMatch(value);
  if (match == null) {
    throw InvalidPriceException(text, PriceErrorKind.invalid);
  }

  final euros = BigInt.parse(match.group(1)!);
  final centsText = (match.group(2) ?? '').padRight(2, '0');
  final cents = BigInt.parse(centsText);
  final result = euros * BigInt.from(100) + cents;
  if (result > BigInt.parse('9223372036854775807')) {
    throw InvalidPriceException(text, PriceErrorKind.invalid);
  }
  return result.toInt();
}
