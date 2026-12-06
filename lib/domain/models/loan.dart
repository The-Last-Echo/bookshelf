enum LoanDirection {
  lent('lent'),
  borrowed('borrowed');

  const LoanDirection(this.databaseValue);

  final String databaseValue;

  static LoanDirection fromDatabaseValue(String value) {
    return LoanDirection.values.firstWhere(
      (direction) => direction.databaseValue == value,
    );
  }
}

class Loan {
  const Loan({
    required this.id,
    required this.copyId,
    required this.direction,
    required this.personName,
    required this.startedOn,
    this.dueOn,
    this.returnedOn,
    required this.createdAt,
  });

  final String id;
  final String copyId;
  final LoanDirection direction;
  final String personName;
  final DateTime startedOn;
  final DateTime? dueOn;
  final DateTime? returnedOn;
  final DateTime createdAt;

  LoanStatus statusOn(DateTime today) {
    if (returnedOn != null) {
      return LoanStatus.rendu;
    }
    if (dueOn != null && dueOn!.isBefore(_calendarDate(today))) {
      return LoanStatus.enRetard;
    }
    return LoanStatus.enCours;
  }
}

enum LoanStatus { enCours, enRetard, rendu }

DateTime _calendarDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
