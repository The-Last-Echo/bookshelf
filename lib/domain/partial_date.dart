enum PartialDatePrecision {
  day('day'),
  month('month'),
  year('year');

  const PartialDatePrecision(this.databaseValue);

  final String databaseValue;

  static PartialDatePrecision fromDatabaseValue(String value) {
    return PartialDatePrecision.values.firstWhere(
      (precision) => precision.databaseValue == value,
    );
  }
}

class PartialDate {
  PartialDate({required this.year, this.month, this.day}) {
    if (year < 1 || year > 9999) {
      throw ArgumentError.value(year, 'year', 'Must be between 1 and 9999.');
    }
    if (month != null && (month! < 1 || month! > 12)) {
      throw ArgumentError.value(month, 'month', 'Must be between 1 and 12.');
    }
    if (day != null && month == null) {
      throw ArgumentError.value(day, 'day', 'A day requires a month.');
    }
    if (day != null) {
      final daysInMonth = DateTime.utc(year, month! + 1, 0).day;
      if (day! < 1 || day! > daysInMonth) {
        throw ArgumentError.value(day, 'day', 'Invalid day for the month.');
      }
    }
  }

  factory PartialDate.fromStorage(DateTime date, String precision) {
    return switch (PartialDatePrecision.fromDatabaseValue(precision)) {
      PartialDatePrecision.day => PartialDate(
        year: date.year,
        month: date.month,
        day: date.day,
      ),
      PartialDatePrecision.month => PartialDate(
        year: date.year,
        month: date.month,
      ),
      PartialDatePrecision.year => PartialDate(year: date.year),
    };
  }

  final int year;
  final int? month;
  final int? day;

  PartialDatePrecision get precision {
    if (day != null) {
      return PartialDatePrecision.day;
    }
    if (month != null) {
      return PartialDatePrecision.month;
    }
    return PartialDatePrecision.year;
  }

  DateTime get storedDate => DateTime.utc(year, month ?? 1, day ?? 1);

  DateTime get lastDayOfPeriod {
    if (month == null) {
      return DateTime.utc(year, 12, 31);
    }
    if (day != null) {
      return storedDate;
    }
    return DateTime.utc(year, month! + 1, 0);
  }

  bool isInFuture(DateTime Function() clock) {
    final now = clock();
    if (year != now.year) {
      return year > now.year;
    }
    if (month == null) {
      return false;
    }
    if (month != now.month) {
      return month! > now.month;
    }
    if (day == null) {
      return false;
    }
    return day! > now.day;
  }

  @override
  bool operator ==(Object other) =>
      other is PartialDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}
