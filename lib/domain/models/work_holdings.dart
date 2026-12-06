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
    required this.nextDueOn,
  });

  final bool possede;
  final bool pretee;
  final bool empruntee;
  final bool enRetard;
  final bool rendu;
  final List<String> personNames;
  final DateTime? nextDueOn;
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
  final namesByLowerCase = <String, String>{};
  for (final loan in activeLoans) {
    namesByLowerCase.putIfAbsent(
      loan.personName.trim().toLowerCase(),
      () => loan.personName.trim(),
    );
  }
  final personNames = namesByLowerCase.values.toList()
    ..sort((left, right) => left.toLowerCase().compareTo(right.toLowerCase()));
  final dueDates =
      activeLoans.map((loan) => loan.dueOn).whereType<DateTime>().toList()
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
    nextDueOn: dueDates.firstOrNull,
  );
}
