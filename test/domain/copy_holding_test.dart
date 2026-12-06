import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/copy_holding.dart';
import 'package:bookshelf/domain/models/loan.dart';
import 'package:bookshelf/domain/models/work_holdings.dart';
import 'package:bookshelf/domain/repositories/loan_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime.utc(2026, 6, 20);

  test('owned copies are possessed or lent based on an active loan', () {
    final copy = _copy('owned', 'owned');
    final returnedLoan = _loan(
      id: 'returned',
      copyId: copy.id,
      direction: LoanDirection.lent,
      returnedOn: DateTime.utc(2026, 6, 10),
    );
    final activeLoan = _loan(
      id: 'active',
      copyId: copy.id,
      direction: LoanDirection.lent,
    );

    expect(
      calculateCopyHolding(
        copy: copy,
        loans: [returnedLoan],
        today: today,
      ).status,
      CopyHoldingStatus.possede,
    );
    expect(
      calculateCopyHolding(
        copy: copy,
        loans: [activeLoan],
        today: today,
      ).status,
      CopyHoldingStatus.pretee,
    );
  });

  test('borrowed copies are borrowed or returned with their loan', () {
    final copy = _copy('borrowed', 'borrowed');
    final activeLoan = _loan(
      id: 'active',
      copyId: copy.id,
      direction: LoanDirection.borrowed,
    );
    final returnedLoan = _loan(
      id: 'returned',
      copyId: copy.id,
      direction: LoanDirection.borrowed,
      returnedOn: DateTime.utc(2026, 6, 10),
    );

    final borrowed = calculateCopyHolding(
      copy: copy,
      loans: [activeLoan],
      today: today,
    );
    final returned = calculateCopyHolding(
      copy: copy,
      loans: [returnedLoan],
      today: today,
    );

    expect(borrowed.status, CopyHoldingStatus.empruntee);
    expect(borrowed.loan, activeLoan);
    expect(returned.status, CopyHoldingStatus.rendue);
    expect(returned.loan, returnedLoan);
    expect(returnedLoan.statusOn(today), LoanStatus.rendu);
  });

  test('an owned copy cannot carry a borrowed loan', () {
    expect(
      () => calculateCopyHolding(
        copy: _copy('owned', 'owned'),
        loans: [
          _loan(
            id: 'borrowed',
            copyId: 'owned',
            direction: LoanDirection.borrowed,
          ),
        ],
        today: today,
      ),
      throwsA(isA<CopyNotBorrowedException>()),
    );
  });

  test('due yesterday is overdue but due today is not', () {
    final copy = _copy('copy', 'owned');
    final overdue = _loan(
      id: 'overdue',
      copyId: copy.id,
      direction: LoanDirection.lent,
      dueOn: DateTime.utc(2026, 6, 19),
    );
    final dueToday = _loan(
      id: 'today',
      copyId: copy.id,
      direction: LoanDirection.lent,
      dueOn: today,
    );

    expect(overdue.statusOn(today), LoanStatus.enRetard);
    expect(dueToday.statusOn(today), LoanStatus.enCours);
  });

  test('work flags cover mixed copies and all borrowed copies returned', () {
    final mixed = calculateWorkHoldings(
      copies: [_copy('owned', 'owned'), _copy('lent', 'owned')],
      loans: [
        _loan(
          id: 'active',
          copyId: 'lent',
          direction: LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 19),
        ),
      ],
      today: today,
    );
    final allReturned = calculateWorkHoldings(
      copies: [
        _copy('borrowed-a', 'borrowed'),
        _copy('borrowed-b', 'borrowed'),
      ],
      loans: [
        _loan(
          id: 'returned-a',
          copyId: 'borrowed-a',
          direction: LoanDirection.borrowed,
          returnedOn: DateTime.utc(2026, 6, 10),
        ),
        _loan(
          id: 'returned-b',
          copyId: 'borrowed-b',
          direction: LoanDirection.borrowed,
          returnedOn: DateTime.utc(2026, 6, 12),
        ),
      ],
      today: today,
    );

    expect(mixed.possede, isTrue);
    expect(mixed.pretee, isTrue);
    expect(mixed.empruntee, isFalse);
    expect(mixed.enRetard, isTrue);
    expect(mixed.rendu, isFalse);

    final onlyLent = calculateWorkHoldings(
      copies: [_copy('only-lent', 'owned')],
      loans: [
        _loan(
          id: 'only-lent-loan',
          copyId: 'only-lent',
          direction: LoanDirection.lent,
        ),
      ],
      today: today,
    );
    expect(onlyLent.possede, isTrue);
    expect(onlyLent.pretee, isTrue);

    expect(allReturned.possede, isFalse);
    expect(allReturned.rendu, isTrue);
  });

  test('work uses the closest due date from its active loans', () {
    final holdings = calculateWorkHoldings(
      copies: [_copy('later', 'owned'), _copy('sooner', 'owned')],
      loans: [
        _loan(
          id: 'later-loan',
          copyId: 'later',
          direction: LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 30),
        ),
        _loan(
          id: 'sooner-loan',
          copyId: 'sooner',
          direction: LoanDirection.lent,
          dueOn: DateTime.utc(2026, 6, 25),
        ),
      ],
      today: today,
    );

    expect(holdings.nextDueOn, DateTime.utc(2026, 6, 25));
    expect(holdings.personNames, ['Alex']);
  });
}

Copy _copy(String id, String ownership) => Copy(
  id: id,
  editionId: 'edition',
  ownership: ownership,
  purchaseDate: null,
  purchasePriceCents: null,
  currency: 'EUR',
  purchasePlace: null,
  condition: null,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Loan _loan({
  required String id,
  required String copyId,
  required LoanDirection direction,
  DateTime? dueOn,
  DateTime? returnedOn,
}) => Loan(
  id: id,
  copyId: copyId,
  direction: direction,
  personName: 'Alex',
  startedOn: DateTime.utc(2026, 6, 1),
  dueOn: dueOn,
  returnedOn: returnedOn,
  createdAt: DateTime.utc(2026, 6, 1),
);
