import 'package:bookshelf/domain/isbn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps a valid ISBN-13', () {
    expect(normalizeIsbn('9780306406157'), '9780306406157');
  });

  test('converts a valid ISBN-10 to ISBN-13', () {
    expect(normalizeIsbn('0306406152'), '9780306406157');
  });

  test('removes spaces and hyphens before validation', () {
    expect(normalizeIsbn(' 0-306-40615-2 '), '9780306406157');
  });

  test('throws a typed error for an invalid checksum', () {
    expect(
      () => normalizeIsbn('9780306406158'),
      throwsA(isA<InvalidIsbnException>()),
    );
  });

  test('normalizes a valid scanned 978 EAN-13', () {
    expect(normalizeScannedIsbn13('9780306406157'), '9780306406157');
  });

  test('normalizes a valid scanned 979 EAN-13', () {
    expect(normalizeScannedIsbn13('9791234567896'), '9791234567896');
  });

  test('rejects a scanned EAN-13 with an invalid checksum', () {
    expect(normalizeScannedIsbn13('9780306406158'), isNull);
  });

  test('rejects a scanned EAN-13 that is not a book', () {
    expect(normalizeScannedIsbn13('4006381333931'), isNull);
  });

  test('rejects a 12-digit scanned value', () {
    expect(normalizeScannedIsbn13('978030640615'), isNull);
  });

  test('rejects an empty scanned value', () {
    expect(normalizeScannedIsbn13(''), isNull);
  });

  test('rejects scanned text containing spaces', () {
    expect(normalizeScannedIsbn13('978 0306406157'), isNull);
  });
}
