import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/loan.dart';
import 'package:bookshelf/domain/repositories/loan_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftLoanRepository repository;
  late DriftWorkRepository workRepository;
  late DateTime now;
  var nextId = 0;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime(2026, 6, 20, 12);
    nextId = 0;
    repository = DriftLoanRepository(
      database,
      idGenerator: () => 'loan-${nextId++}',
      clock: () => now,
    );
    workRepository = DriftWorkRepository(
      database,
      idGenerator: () => 'work-${nextId++}',
      clock: () => now,
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<String> createOwnedCopy() async {
    await workRepository.createWork(
      title: 'Owned copy ${nextId++}',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: const CopyDraft(),
    );
    return (await database.select(database.copies).get()).last.id;
  }

  Future<String> createBorrowedCopy() async {
    await workRepository.createWork(
      title: 'Borrowed copy ${nextId++}',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: CopyDraft(
        ownership: 'borrowed',
        borrowDraft: BorrowDraft(
          personName: 'Lender',
          startedOn: DateTime(2026, 6, 1),
        ),
      ),
    );
    return (await database.select(database.copies).get()).last.id;
  }

  test('lendCopy trims the person and stores calendar dates', () async {
    final copyId = await createOwnedCopy();

    final loan = await repository.lendCopy(
      copyId,
      '  Alex Martin  ',
      DateTime(2026, 6, 1, 23, 45),
      DateTime(2026, 6, 25, 16),
    );

    expect(loan.direction, LoanDirection.lent);
    expect(loan.personName, 'Alex Martin');
    expect(loan.startedOn, DateTime.utc(2026, 6, 1));
    expect(loan.dueOn, DateTime.utc(2026, 6, 25));
    expect(loan.createdAt, now.toUtc());
  });

  test('lendCopy rejects missing, borrowed, and already lent copies', () async {
    final ownedCopyId = await createOwnedCopy();
    final borrowedCopyId = await createBorrowedCopy();
    await repository.lendCopy(ownedCopyId, 'Alex', DateTime(2026, 6, 1));

    await expectLater(
      repository.lendCopy('missing', 'Alex', DateTime(2026, 6, 1)),
      throwsA(isA<CopyNotFoundException>()),
    );
    await expectLater(
      repository.lendCopy(borrowedCopyId, 'Alex', DateTime(2026, 6, 1)),
      throwsA(isA<CopyNotOwnedException>()),
    );
    await expectLater(
      repository.lendCopy(ownedCopyId, 'Alex', DateTime(2026, 6, 2)),
      throwsA(isA<LoanAlreadyInProgressException>()),
    );
  });

  test('loan creation rejects empty names and invalid dates', () async {
    final copyId = await createOwnedCopy();

    await expectLater(
      repository.lendCopy(copyId, '  ', DateTime(2026, 6, 1)),
      throwsA(isA<EmptyPersonNameException>()),
    );
    await expectLater(
      repository.lendCopy(copyId, 'Alex', DateTime(2026, 6, 21)),
      throwsA(isA<LoanStartDateInFutureException>()),
    );
    await expectLater(
      repository.lendCopy(
        copyId,
        'Alex',
        DateTime(2026, 6, 10),
        DateTime(2026, 6, 9),
      ),
      throwsA(isA<LoanDueDateBeforeStartException>()),
    );
    expect(await database.select(database.loans).get(), isEmpty);
  });

  test('returnLoan validates dates and rejects a second return', () async {
    final copyId = await createOwnedCopy();
    await expectLater(
      repository.returnLoan('missing', DateTime(2026, 6, 20)),
      throwsA(isA<LoanNotFoundException>()),
    );
    final loan = await repository.lendCopy(
      copyId,
      'Alex',
      DateTime(2026, 6, 10),
    );

    await expectLater(
      repository.returnLoan(loan.id, DateTime(2026, 6, 9)),
      throwsA(isA<LoanReturnDateBeforeStartException>()),
    );
    await expectLater(
      repository.returnLoan(loan.id, DateTime(2026, 6, 21)),
      throwsA(isA<LoanReturnDateInFutureException>()),
    );
    final returned = await repository.returnLoan(
      loan.id,
      DateTime(2026, 6, 20, 23),
    );
    expect(returned.returnedOn, DateTime.utc(2026, 6, 20));
    expect(
      (await (database.select(
        database.loans,
      )..where((row) => row.id.equals(loan.id))).getSingle()).updatedAt,
      now.toUtc(),
    );
    await expectLater(
      repository.returnLoan(loan.id, DateTime(2026, 6, 20)),
      throwsA(isA<LoanAlreadyReturnedException>()),
    );
  });

  test('a returned lent copy can be lent again', () async {
    final copyId = await createOwnedCopy();
    final first = await repository.lendCopy(
      copyId,
      'Alex',
      DateTime(2026, 6, 1),
    );
    await repository.returnLoan(first.id, DateTime(2026, 6, 10));

    final second = await repository.lendCopy(
      copyId,
      'Sam',
      DateTime(2026, 6, 11),
    );

    expect(second.id, isNot(first.id));
    expect(second.returnedOn, isNull);
  });

  test(
    'setDueDate updates an active loan and rejects invalid or returned loans',
    () async {
      final copyId = await createOwnedCopy();
      final loan = await repository.lendCopy(
        copyId,
        'Alex',
        DateTime(2026, 6, 10),
      );

      final updated = await repository.setDueDate(
        loan.id,
        DateTime(2026, 6, 21, 18),
      );
      expect(updated.dueOn, DateTime.utc(2026, 6, 21));
      expect(
        (await (database.select(
          database.loans,
        )..where((row) => row.id.equals(loan.id))).getSingle()).updatedAt,
        now.toUtc(),
      );
      expect((await repository.setDueDate(loan.id, null)).dueOn, isNull);
      await expectLater(
        repository.setDueDate(loan.id, DateTime(2026, 6, 9)),
        throwsA(isA<LoanDueDateBeforeStartException>()),
      );

      await repository.returnLoan(loan.id, DateTime(2026, 6, 20));
      await expectLater(
        repository.setDueDate(loan.id, null),
        throwsA(isA<LoanAlreadyReturnedException>()),
      );
    },
  );

  test(
    'deleteLoan soft deletes lent loans and refuses borrowed loans',
    () async {
      final lentCopyId = await createOwnedCopy();
      final borrowedCopyId = await createBorrowedCopy();
      final lent = await repository.lendCopy(
        lentCopyId,
        'Alex',
        DateTime(2026, 6, 1),
      );
      final borrowed = (await database.select(database.loans).get())
          .singleWhere((row) => row.copyId == borrowedCopyId);

      await expectLater(
        repository.deleteLoan(borrowed.id),
        throwsA(isA<LoanCannotBeDeletedException>()),
      );
      await repository.deleteLoan(lent.id);

      final rows = await database.select(database.loans).get();
      expect(
        rows.singleWhere((row) => row.id == lent.id).deletedAt,
        now.toUtc(),
      );
      expect(
        rows.singleWhere((row) => row.id == borrowed.id).deletedAt,
        isNull,
      );
      expect(borrowed.copyId, borrowedCopyId);
    },
  );

  test('watchLoansForWork sorts history and emits returns', () async {
    final copyId = await createOwnedCopy();
    final workId = (await database.select(database.works).getSingle()).id;
    final iterator = StreamIterator<List<Loan>>(
      repository.watchLoansForWork(workId),
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current, isEmpty);

    final older = await repository.lendCopy(
      copyId,
      'Older',
      DateTime(2026, 6, 1),
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.map((loan) => loan.id), [older.id]);

    await repository.returnLoan(older.id, DateTime(2026, 6, 2));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.single.returnedOn, DateTime.utc(2026, 6, 2));

    now = DateTime(2026, 6, 20, 13);
    final newer = await repository.lendCopy(
      copyId,
      'Newer',
      DateTime(2026, 6, 1),
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.map((loan) => loan.id), [newer.id, older.id]);

    await repository.returnLoan(newer.id, DateTime(2026, 6, 4));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.first.returnedOn, DateTime.utc(2026, 6, 4));

    final newest = await repository.lendCopy(
      copyId,
      'Newest',
      DateTime(2026, 6, 1),
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.map((loan) => loan.id), [
      newest.id,
      newer.id,
      older.id,
    ]);
    await iterator.cancel();
  });

  test(
    'previousPersonNames deduplicates case-insensitively and sorts',
    () async {
      final firstCopy = await createOwnedCopy();
      final secondCopy = await createOwnedCopy();
      final thirdCopy = await createOwnedCopy();
      final first = await repository.lendCopy(
        firstCopy,
        'Élodie',
        DateTime(2026, 6, 1),
      );
      await repository.lendCopy(secondCopy, 'alice', DateTime(2026, 6, 1));
      await repository.lendCopy(thirdCopy, 'élODIE', DateTime(2026, 6, 1));
      await repository.deleteLoan(first.id);

      expect(await repository.previousPersonNames(), ['alice', 'élODIE']);
    },
  );
}
