import 'package:bookshelf/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats calendar dates with French month names', () {
    expect(Strings.formatDate(DateTime.utc(2026, 12, 6)), '6 décembre 2026');
  });
}
