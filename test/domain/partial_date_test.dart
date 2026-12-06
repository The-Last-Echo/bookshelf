import 'package:bookshelf/domain/partial_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PartialDate validation', () {
    test('requires a valid year, month and day combination', () {
      expect(() => PartialDate(year: 0), throwsArgumentError);
      expect(() => PartialDate(year: 10000), throwsArgumentError);
      expect(() => PartialDate(year: 2026, month: 0), throwsArgumentError);
      expect(() => PartialDate(year: 2026, month: 13), throwsArgumentError);
      expect(() => PartialDate(year: 2026, day: 1), throwsArgumentError);
      expect(
        () => PartialDate(year: 2026, month: 2, day: 29),
        throwsArgumentError,
      );
      expect(
        PartialDate(year: 2024, month: 2, day: 29).precision,
        PartialDatePrecision.day,
      );
    });
  });

  test('stores the first day of its precision as a UTC calendar date', () {
    final year = PartialDate(year: 2026);
    final month = PartialDate(year: 2026, month: 6);
    final day = PartialDate(year: 2026, month: 6, day: 20);

    expect(year.storedDate, DateTime.utc(2026, 1, 1));
    expect(year.precision.databaseValue, 'year');
    expect(month.storedDate, DateTime.utc(2026, 6, 1));
    expect(month.precision.databaseValue, 'month');
    expect(day.storedDate, DateTime.utc(2026, 6, 20));
    expect(day.precision.databaseValue, 'day');
    expect(PartialDate.fromStorage(month.storedDate, 'month').month, 6);
  });

  test('returns the last day in the represented period', () {
    expect(PartialDate(year: 2026).lastDayOfPeriod, DateTime.utc(2026, 12, 31));
    expect(
      PartialDate(year: 2024, month: 2).lastDayOfPeriod,
      DateTime.utc(2024, 2, 29),
    );
    expect(
      PartialDate(year: 2026, month: 6, day: 20).lastDayOfPeriod,
      DateTime.utc(2026, 6, 20),
    );
  });

  test('checks future dates using the injected local clock', () {
    DateTime clock() => DateTime(2026, 6, 20, 23);

    expect(PartialDate(year: 2027).isInFuture(clock), isTrue);
    expect(PartialDate(year: 2026).isInFuture(clock), isFalse);
    expect(PartialDate(year: 2026, month: 7).isInFuture(clock), isTrue);
    expect(PartialDate(year: 2026, month: 6).isInFuture(clock), isFalse);
    expect(
      PartialDate(year: 2026, month: 6, day: 21).isInFuture(clock),
      isTrue,
    );
    expect(
      PartialDate(year: 2026, month: 6, day: 20).isInFuture(clock),
      isFalse,
    );
  });
}
