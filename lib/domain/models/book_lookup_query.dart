import '../isbn.dart';

enum BookLookupInputKind { empty, isbn, invalidIsbn, text }

class BookLookupQuery {
  const BookLookupQuery(this.kind, this.value);

  final BookLookupInputKind kind;
  final String? value;
}

BookLookupQuery parseBookLookupQuery(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return const BookLookupQuery(BookLookupInputKind.empty, null);
  }

  final compact = trimmed.replaceAll(RegExp(r'[\s-]'), '');
  if (RegExp(r'^[0-9Xx]+$').hasMatch(compact) &&
      (compact.length == 10 || compact.length == 13)) {
    try {
      return BookLookupQuery(BookLookupInputKind.isbn, normalizeIsbn(trimmed));
    } on InvalidIsbnException {
      return const BookLookupQuery(BookLookupInputKind.invalidIsbn, null);
    }
  }

  return BookLookupQuery(BookLookupInputKind.text, trimmed);
}
