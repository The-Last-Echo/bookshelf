import 'package:bookshelf/domain/models/book_lookup_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('classifies an empty query without a value', () {
    expect(parseBookLookupQuery('  ').kind, BookLookupInputKind.empty);
  });

  test('normalizes a valid ISBN-10 with tolerated hyphens', () {
    final query = parseBookLookupQuery(' 0-306-40615-2 ');

    expect(query.kind, BookLookupInputKind.isbn);
    expect(query.value, '9780306406157');
  });

  test('recognizes an ISBN-shaped value with an invalid checksum', () {
    expect(
      parseBookLookupQuery('978-0306406158').kind,
      BookLookupInputKind.invalidIsbn,
    );
  });

  test('keeps other input as a trimmed text query', () {
    final query = parseBookLookupQuery('  Ursula Le Guin  ');

    expect(query.kind, BookLookupInputKind.text);
    expect(query.value, 'Ursula Le Guin');
  });
}
