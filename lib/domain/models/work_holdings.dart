import 'copy.dart';
import 'copy_holding.dart';
import 'loan.dart';

class WorkHoldings {
  const WorkHoldings({
    required this.possede,
    required this.pretee,
    required this.empruntee,
    required this.enRetard,
    required this.rendu,
    required this.personNames,
    required this.lentPersonNames,
    required this.borrowedPersonNames,
    required this.nextDueOn,
    required this.nextLentDueOn,
    required this.nextBorrowedDueOn,
  });

  final bool possede;
  final bool pretee;
  final bool empruntee;
  final bool enRetard;
  final bool rendu;
  final List<String> personNames;
  final List<String> lentPersonNames;
  final List<String> borrowedPersonNames;
  final DateTime? nextDueOn;
  final DateTime? nextLentDueOn;
  final DateTime? nextBorrowedDueOn;
}

WorkHoldings calculateWorkHoldings({
  required Iterable<Copy> copies,
  required Iterable<Loan> loans,
  required DateTime today,
}) {
  final activeCopies = copies.where((copy) => copy.deletedAt == null).toList();
  final activeCopyIds = activeCopies.map((copy) => copy.id).toSet();
  final workLoans = loans
      .where((loan) => activeCopyIds.contains(loan.copyId))
      .toList();
  final holdings = activeCopies
      .map(
        (copy) =>
            calculateCopyHolding(copy: copy, loans: workLoans, today: today),
      )
      .toList();
  final activeLoans = workLoans
      .where((loan) => loan.returnedOn == null)
      .toList();
  final lentPersonNames = _uniquePersonNames(
    activeLoans
        .where((loan) => loan.direction == LoanDirection.lent)
        .map((loan) => loan.personName),
  );
  final borrowedPersonNames = _uniquePersonNames(
    activeLoans
        .where((loan) => loan.direction == LoanDirection.borrowed)
        .map((loan) => loan.personName),
  );
  final personNames = _uniquePersonNames(
    activeLoans.map((loan) => loan.personName),
  );
  final dueDates =
      activeLoans.map((loan) => loan.dueOn).whereType<DateTime>().toList()
        ..sort();
  final lentDueDates =
      activeLoans
          .where((loan) => loan.direction == LoanDirection.lent)
          .map((loan) => loan.dueOn)
          .whereType<DateTime>()
          .toList()
        ..sort();
  final borrowedDueDates =
      activeLoans
          .where((loan) => loan.direction == LoanDirection.borrowed)
          .map((loan) => loan.dueOn)
          .whereType<DateTime>()
          .toList()
        ..sort();

  return WorkHoldings(
    possede: activeCopies.any((copy) => copy.ownership == 'owned'),
    pretee: holdings.any(
      (holding) => holding.status == CopyHoldingStatus.pretee,
    ),
    empruntee: holdings.any(
      (holding) => holding.status == CopyHoldingStatus.empruntee,
    ),
    enRetard: holdings.any((holding) => holding.isOverdue),
    rendu:
        holdings.isNotEmpty &&
        holdings.every((holding) => holding.status == CopyHoldingStatus.rendue),
    personNames: List.unmodifiable(personNames),
    lentPersonNames: List.unmodifiable(lentPersonNames),
    borrowedPersonNames: List.unmodifiable(borrowedPersonNames),
    nextDueOn: dueDates.firstOrNull,
    nextLentDueOn: lentDueDates.firstOrNull,
    nextBorrowedDueOn: borrowedDueDates.firstOrNull,
  );
}

List<String> _uniquePersonNames(Iterable<String> values) {
  final names = <String, String>{};
  for (final value in values) {
    final name = value.trim();
    names.putIfAbsent(name.toLowerCase(), () => name);
  }
  return names.values.toList()
    ..sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
}
