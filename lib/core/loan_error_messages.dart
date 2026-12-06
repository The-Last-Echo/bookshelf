import '../domain/repositories/loan_errors.dart';
import 'strings.dart';

String loanErrorMessage(Object error) {
  if (error is CopyNotFoundException) {
    return Strings.loanCopyNotFound;
  }
  if (error is CopyNotOwnedException) {
    return Strings.loanCopyNotOwned;
  }
  if (error is CopyNotBorrowedException) {
    return Strings.loanCopyNotBorrowed;
  }
  if (error is LoanAlreadyInProgressException) {
    return Strings.loanAlreadyInProgress;
  }
  if (error is LoanNotFoundException) {
    return Strings.loanNotFound;
  }
  if (error is LoanAlreadyReturnedException) {
    return Strings.loanAlreadyReturned;
  }
  if (error is EmptyPersonNameException) {
    return Strings.loanPersonRequired;
  }
  if (error is LoanStartDateInFutureException) {
    return Strings.loanStartDateInFuture;
  }
  if (error is LoanDueDateBeforeStartException) {
    return Strings.loanDueDateBeforeStart;
  }
  if (error is LoanReturnDateBeforeStartException) {
    return Strings.loanReturnDateBeforeStart;
  }
  if (error is LoanReturnDateInFutureException) {
    return Strings.loanReturnDateInFuture;
  }
  if (error is BorrowedCopyRequiresLoanException) {
    return Strings.borrowedCopyRequiresLoan;
  }
  if (error is OwnedCopyCannotHaveLoanException) {
    return Strings.ownedCopyCannotHaveLoan;
  }
  if (error is LoanCannotBeDeletedException) {
    return Strings.borrowedLoanCannotBeDeleted;
  }
  if (error is InvalidCopyOwnershipException) {
    return Strings.invalidCopyOrigin;
  }
  if (error is LoanRepositoryException) {
    return Strings.loanOperationFailed;
  }
  return Strings.loanOperationFailed;
}
