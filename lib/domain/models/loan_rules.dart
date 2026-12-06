import '../repositories/loan_errors.dart';

class ValidatedLoanDates {
  const ValidatedLoanDates({
    required this.personName,
    required this.startedOn,
    required this.dueOn,
  });

  final String personName;
  final DateTime startedOn;
  final DateTime? dueOn;
}

ValidatedLoanDates validateLoanDraft({
  required String personName,
  required DateTime startedOn,
  required DateTime? dueOn,
  required DateTime today,
}) {
  final trimmedName = personName.trim();
  if (trimmedName.isEmpty) {
    throw const EmptyPersonNameException();
  }
  final normalizedStart = calendarDate(startedOn);
  if (normalizedStart.isAfter(calendarDate(today))) {
    throw const LoanStartDateInFutureException();
  }
  final normalizedDue = dueOn == null ? null : calendarDate(dueOn);
  if (normalizedDue != null && normalizedDue.isBefore(normalizedStart)) {
    throw const LoanDueDateBeforeStartException();
  }
  return ValidatedLoanDates(
    personName: trimmedName,
    startedOn: normalizedStart,
    dueOn: normalizedDue,
  );
}

DateTime validateLoanReturnDate({
  required DateTime returnedOn,
  required DateTime startedOn,
  required DateTime today,
}) {
  final normalizedReturn = calendarDate(returnedOn);
  if (normalizedReturn.isBefore(calendarDate(startedOn))) {
    throw const LoanReturnDateBeforeStartException();
  }
  if (normalizedReturn.isAfter(calendarDate(today))) {
    throw const LoanReturnDateInFutureException();
  }
  return normalizedReturn;
}

DateTime? validateLoanDueDate({
  required DateTime? dueOn,
  required DateTime startedOn,
}) {
  final normalizedDue = dueOn == null ? null : calendarDate(dueOn);
  if (normalizedDue != null &&
      normalizedDue.isBefore(calendarDate(startedOn))) {
    throw const LoanDueDateBeforeStartException();
  }
  return normalizedDue;
}

DateTime calendarDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
