import '../repositories/loan_errors.dart';
import 'copy.dart';
import 'loan.dart';

enum CopyHoldingStatus { possede, pretee, empruntee, rendue }

class CopyHolding {
  const CopyHolding({
    required this.status,
    required this.loan,
    required this.isOverdue,
  });

  final CopyHoldingStatus status;
  final Loan? loan;
  final bool isOverdue;
}

CopyHolding calculateCopyHolding({
  required Copy copy,
  required Iterable<Loan> loans,
  required DateTime today,
}) {
  final copyLoans = loans.where((loan) => loan.copyId == copy.id).toList()
    ..sort(_compareLoanRecency);
  final activeLoans = copyLoans.where((loan) => loan.returnedOn == null);
  final activeLoan = activeLoans.firstOrNull;

  if (copy.ownership == 'owned') {
    if (activeLoan?.direction == LoanDirection.borrowed) {
      throw CopyNotBorrowedException(copy.id);
    }
    final loan = activeLoan;
    final overdue = loan != null && loan.statusOn(today) == LoanStatus.enRetard;
    return CopyHolding(
      status: loan == null
          ? CopyHoldingStatus.possede
          : CopyHoldingStatus.pretee,
      loan: loan,
      isOverdue: overdue,
    );
  }

  if (copy.ownership != 'borrowed') {
    throw InvalidCopyOwnershipException(copy.ownership);
  }

  final borrowedLoans = copyLoans
      .where((loan) => loan.direction == LoanDirection.borrowed)
      .toList();
  if (borrowedLoans.isEmpty ||
      copyLoans.any((loan) => loan.direction == LoanDirection.lent)) {
    throw BorrowedCopyRequiresLoanException(copy.id);
  }
  final loan = borrowedLoans.first;
  final overdue = loan.statusOn(today) == LoanStatus.enRetard;
  return CopyHolding(
    status: loan.returnedOn == null
        ? CopyHoldingStatus.empruntee
        : CopyHoldingStatus.rendue,
    loan: loan,
    isOverdue: overdue,
  );
}

int _compareLoanRecency(Loan left, Loan right) {
  final startedOrder = right.startedOn.compareTo(left.startedOn);
  if (startedOrder != 0) {
    return startedOrder;
  }
  final createdOrder = right.createdAt.compareTo(left.createdAt);
  return createdOrder != 0 ? createdOrder : right.id.compareTo(left.id);
}
