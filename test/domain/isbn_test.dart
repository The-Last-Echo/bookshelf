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
}
