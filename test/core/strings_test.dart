import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats calendar dates with French month names', () {
    expect(Strings.formatDate(DateTime.utc(2026, 12, 6)), '6 décembre 2026');
  });

  test('formats day, month, year and unknown partial dates', () {
    expect(
      Strings.formatPartialDate(PartialDate(year: 2026, month: 12, day: 6)),
      '6 décembre 2026',
    );
    expect(
      Strings.formatPartialDate(PartialDate(year: 2026, month: 12)),
      'décembre 2026',
    );
    expect(Strings.formatPartialDate(PartialDate(year: 2026)), '2026');
    expect(Strings.formatPartialDate(null), 'Date inconnue');
  });
}
