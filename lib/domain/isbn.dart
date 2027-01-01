class InvalidIsbnException implements Exception {
  const InvalidIsbnException(this.value);

  final String value;

  @override
  String toString() => 'Invalid ISBN: $value';
}

String normalizeIsbn(String isbn) {
  final normalized = isbn.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  if (_isValidIsbn13(normalized)) {
    return normalized;
  }
  if (_isValidIsbn10(normalized)) {
    final isbn13Prefix = '978${normalized.substring(0, 9)}';
    final checkDigit = _isbn13CheckDigit(isbn13Prefix);
    return '$isbn13Prefix$checkDigit';
  }

  throw InvalidIsbnException(isbn);
}

String? normalizeScannedIsbn13(String text) {
  if (!RegExp(r'^\d{13}$').hasMatch(text)) {
    return null;
  }
  if (!text.startsWith('978') && !text.startsWith('979')) {
    return null;
  }
  try {
    final normalized = normalizeIsbn(text);
    return normalized == text && _isValidIsbn13(normalized)
        ? normalized
        : null;
  } on InvalidIsbnException {
    return null;
  }
}

bool _isValidIsbn10(String isbn) {
  if (!RegExp(r'^\d{9}[\dX]$').hasMatch(isbn)) {
    return false;
  }

  var checksum = 0;
  for (var index = 0; index < 10; index++) {
    final digit = isbn[index] == 'X' ? 10 : int.parse(isbn[index]);
    checksum += digit * (10 - index);
  }
  return checksum % 11 == 0;
}

bool _isValidIsbn13(String isbn) {
  if (!RegExp(r'^\d{13}$').hasMatch(isbn)) {
    return false;
  }

  return isbn[12] == _isbn13CheckDigit(isbn.substring(0, 12));
}

String _isbn13CheckDigit(String firstTwelveDigits) {
  var sum = 0;
  for (var index = 0; index < 12; index++) {
    final weight = index.isEven ? 1 : 3;
    sum += int.parse(firstTwelveDigits[index]) * weight;
  }
  return ((10 - sum % 10) % 10).toString();
}
