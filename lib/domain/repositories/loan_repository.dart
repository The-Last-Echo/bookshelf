import '../models/loan.dart';

abstract interface class LoanRepository {
  Future<Loan> lendCopy(
    String copyId,
    String personName,
    DateTime startedOn, [
    DateTime? dueOn,
  ]);

  Future<Loan> returnLoan(String loanId, DateTime returnedOn);

  Future<Loan> setDueDate(String loanId, DateTime? dueOn);

  Future<void> deleteLoan(String loanId);

  Stream<List<Loan>> watchLoansForWork(String workId);

  Future<List<String>> previousPersonNames();
}
