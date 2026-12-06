abstract class LoanRepositoryException implements Exception {
  const LoanRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class CopyNotFoundException extends LoanRepositoryException {
  const CopyNotFoundException(String copyId)
    : super('Copy "$copyId" was not found.');
}

final class CopyNotOwnedException extends LoanRepositoryException {
  const CopyNotOwnedException(String copyId)
    : super('Copy "$copyId" is not owned.');
}

final class CopyNotBorrowedException extends LoanRepositoryException {
  const CopyNotBorrowedException(String copyId)
    : super('Copy "$copyId" is not borrowed.');
}

final class LoanAlreadyInProgressException extends LoanRepositoryException {
  const LoanAlreadyInProgressException(String copyId)
    : super('Copy "$copyId" already has a loan in progress.');
}

final class LoanNotFoundException extends LoanRepositoryException {
  const LoanNotFoundException(String loanId)
    : super('Loan "$loanId" was not found.');
}

final class LoanAlreadyReturnedException extends LoanRepositoryException {
  const LoanAlreadyReturnedException(String loanId)
    : super('Loan "$loanId" has already been returned.');
}

final class EmptyPersonNameException extends LoanRepositoryException {
  const EmptyPersonNameException() : super('A person name must not be empty.');
}

final class LoanStartDateInFutureException extends LoanRepositoryException {
  const LoanStartDateInFutureException()
    : super('A loan start date must not be in the future.');
}

final class LoanDueDateBeforeStartException extends LoanRepositoryException {
  const LoanDueDateBeforeStartException()
    : super('A loan due date must not be before its start date.');
}

final class LoanReturnDateBeforeStartException extends LoanRepositoryException {
  const LoanReturnDateBeforeStartException()
    : super('A loan return date must not be before its start date.');
}

final class LoanReturnDateInFutureException extends LoanRepositoryException {
  const LoanReturnDateInFutureException()
    : super('A loan return date must not be in the future.');
}

final class BorrowedCopyRequiresLoanException extends LoanRepositoryException {
  const BorrowedCopyRequiresLoanException([String? copyId])
    : super(
        copyId == null
            ? 'A borrowed copy must have a borrowed loan.'
            : 'Borrowed copy "$copyId" must have a borrowed loan.',
      );
}

final class OwnedCopyCannotHaveLoanException extends LoanRepositoryException {
  const OwnedCopyCannotHaveLoanException()
    : super('An owned copy cannot have a borrowed loan draft.');
}

final class InvalidCopyOwnershipException extends LoanRepositoryException {
  const InvalidCopyOwnershipException(String ownership)
    : super('Copy ownership "$ownership" is invalid.');
}

final class LoanCannotBeDeletedException extends LoanRepositoryException {
  const LoanCannotBeDeletedException(String loanId)
    : super('Borrowed loan "$loanId" cannot be deleted.');
}
