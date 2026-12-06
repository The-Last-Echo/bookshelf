import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/loan.dart';
import '../../domain/models/loan_rules.dart';
import '../../domain/repositories/loan_errors.dart';
import '../../domain/repositories/loan_repository.dart';
import '../database/app_database.dart';

class DriftLoanRepository implements LoanRepository {
  DriftLoanRepository(
    this._database, {
    String Function()? idGenerator,
    DateTime Function()? clock,
  }) : _idGenerator = idGenerator ?? const Uuid().v4,
       _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  @override
  Future<Loan> lendCopy(
    String copyId,
    String personName,
    DateTime startedOn, [
    DateTime? dueOn,
  ]) async {
    final dates = validateLoanDraft(
      personName: personName,
      startedOn: startedOn,
      dueOn: dueOn,
      today: _today(),
    );
    return _database.transaction(() async {
      final copy =
          await (_database.select(
                _database.copies,
              )..where((row) => row.id.equals(copyId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (copy == null) {
        throw CopyNotFoundException(copyId);
      }
      if (copy.ownership != 'owned') {
        throw CopyNotOwnedException(copyId);
      }
      final activeLoan = await _activeLoanForCopy(copyId);
      if (activeLoan != null) {
        throw LoanAlreadyInProgressException(copyId);
      }

      final now = _now();
      final row = await _database
          .into(_database.loans)
          .insertReturning(
            LoansCompanion.insert(
              id: Value(_idGenerator()),
              copyId: copyId,
              direction: LoanDirection.lent.databaseValue,
              personName: dates.personName,
              startDate: dates.startedOn,
              dueDate: Value(dates.dueOn),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return _mapLoan(row);
    });
  }

  @override
  Future<Loan> returnLoan(String loanId, DateTime returnedOn) async {
    return _database.transaction(() async {
      final row = await _findLoan(loanId);
      if (row == null) {
        throw LoanNotFoundException(loanId);
      }
      if (row.returnedDate != null) {
        throw LoanAlreadyReturnedException(loanId);
      }
      final normalizedReturn = validateLoanReturnDate(
        returnedOn: returnedOn,
        startedOn: row.startDate,
        today: _today(),
      );
      final now = _now();
      await (_database.update(
        _database.loans,
      )..where((loan) => loan.id.equals(loanId))).write(
        LoansCompanion(
          returnedDate: Value(normalizedReturn),
          updatedAt: Value(now),
        ),
      );
      return _mapLoan((await _findLoan(loanId))!);
    });
  }

  @override
  Future<Loan> setDueDate(String loanId, DateTime? dueOn) async {
    return _database.transaction(() async {
      final row = await _findLoan(loanId);
      if (row == null) {
        throw LoanNotFoundException(loanId);
      }
      if (row.returnedDate != null) {
        throw LoanAlreadyReturnedException(loanId);
      }
      final normalizedDue = validateLoanDueDate(
        dueOn: dueOn,
        startedOn: row.startDate,
      );
      final now = _now();
      await (_database.update(
        _database.loans,
      )..where((loan) => loan.id.equals(loanId))).write(
        LoansCompanion(dueDate: Value(normalizedDue), updatedAt: Value(now)),
      );
      return _mapLoan((await _findLoan(loanId))!);
    });
  }

  @override
  Future<void> deleteLoan(String loanId) async {
    await _database.transaction(() async {
      final row = await _findLoan(loanId);
      if (row == null) {
        throw LoanNotFoundException(loanId);
      }
      if (row.direction != LoanDirection.lent.databaseValue) {
        throw LoanCannotBeDeletedException(loanId);
      }
      final now = _now();
      await (_database.update(_database.loans)
            ..where((loan) => loan.id.equals(loanId)))
          .write(LoansCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    });
  }

  @override
  Stream<List<Loan>> watchLoansForWork(String workId) {
    return _database
        .customSelect(
          '''
          SELECT loans.id, loans.copy_id, loans.direction, loans.person_name,
                 loans.start_date, loans.due_date, loans.returned_date,
                 loans.created_at
          FROM loans
          INNER JOIN copies ON copies.id = loans.copy_id
          INNER JOIN editions ON editions.id = copies.edition_id
          WHERE editions.work_id = ? AND loans.deleted_at IS NULL
          ORDER BY loans.start_date DESC, loans.created_at DESC, loans.id DESC
          ''',
          variables: [Variable.withString(workId)],
          readsFrom: {_database.loans, _database.copies, _database.editions},
        )
        .watch()
        .map((rows) => rows.map(_mapCustomLoan).toList());
  }

  @override
  Future<List<String>> previousPersonNames() async {
    final rows = await (_database.select(
      _database.loans,
    )..where((loan) => loan.deletedAt.isNull())).get();
    final names = <String, String>{};
    for (final row in rows) {
      final name = row.personName.trim();
      names.putIfAbsent(name.toLowerCase(), () => name);
    }
    return names.values.toList()..sort(
      (left, right) => left.toLowerCase().compareTo(right.toLowerCase()),
    );
  }

  Future<LoanRow?> _findLoan(String loanId) {
    return (_database.select(_database.loans)
          ..where((loan) => loan.id.equals(loanId) & loan.deletedAt.isNull()))
        .getSingleOrNull();
  }

  Future<LoanRow?> _activeLoanForCopy(String copyId) async {
    final rows =
        await (_database.select(_database.loans)..where(
              (loan) =>
                  loan.copyId.equals(copyId) &
                  loan.returnedDate.isNull() &
                  loan.deletedAt.isNull(),
            ))
            .get();
    return rows.firstOrNull;
  }

  Loan _mapLoan(LoanRow row) => Loan(
    id: row.id,
    copyId: row.copyId,
    direction: LoanDirection.fromDatabaseValue(row.direction),
    personName: row.personName,
    startedOn: row.startDate,
    dueOn: row.dueDate,
    returnedOn: row.returnedDate,
    createdAt: row.createdAt,
  );

  Loan _mapCustomLoan(QueryRow row) => Loan(
    id: row.read<String>('id'),
    copyId: row.read<String>('copy_id'),
    direction: LoanDirection.fromDatabaseValue(row.read<String>('direction')),
    personName: row.read<String>('person_name'),
    startedOn: row.read<DateTime>('start_date').toUtc(),
    dueOn: row.read<DateTime?>('due_date')?.toUtc(),
    returnedOn: row.read<DateTime?>('returned_date')?.toUtc(),
    createdAt: row.read<DateTime>('created_at').toUtc(),
  );

  DateTime _now() => _clock().toUtc();

  DateTime _today() => calendarDate(_clock());
}
