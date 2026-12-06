import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/repositories/loan_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository workRepository;
  late DriftLoanRepository loanRepository;
  late DateTime now;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime(2026, 6, 20, 12);
    workRepository = DriftWorkRepository(database, clock: () => now);
    loanRepository = DriftLoanRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  test('createWork atomically creates a borrowed copy and its loan', () async {
    final work = await workRepository.createWork(
      title: 'Borrowed work',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: _borrowedCopy(),
    );

    final copy = await database.select(database.copies).getSingle();
    final loan = await database.select(database.loans).getSingle();
    expect(copy.ownership, 'borrowed');
    expect(loan.copyId, copy.id);
    expect(loan.direction, 'borrowed');
    expect(loan.personName, 'Alex Martin');
    expect(loan.startDate, DateTime.utc(2026, 6, 1));
    expect(loan.dueDate, DateTime.utc(2026, 6, 30));
    expect((await workRepository.getWork(work.id))?.id, work.id);
  });

  test(
    'addCopy and addEdition atomically add borrowed copies with loans',
    () async {
      final work = await workRepository.createWork(
        title: 'Existing work',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
      );
      final editionId =
          (await database.select(database.editions).getSingle()).id;

      final copy = await workRepository.addCopy(editionId, _borrowedCopy());
      final edition = await workRepository.addEdition(
        work.id,
        const EditionDraft(isbn: '9780306406157'),
        copy: _borrowedCopy(),
      );

      final loans = await database.select(database.loans).get();
      expect(copy.ownership, 'borrowed');
      expect(edition.workId, work.id);
      expect(loans, hasLength(2));
      expect(loans.map((loan) => loan.copyId).toSet(), {
        copy.id,
        (await (database.select(
          database.copies,
        )..where((row) => row.editionId.equals(edition.id))).getSingle()).id,
      });
    },
  );

  test('borrow drafts are validated before catalog writes', () async {
    await expectLater(
      workRepository.createWork(
        title: 'Missing borrow draft',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
        copy: const CopyDraft(ownership: 'borrowed'),
      ),
      throwsA(isA<BorrowedCopyRequiresLoanException>()),
    );
    expect(await database.select(database.works).get(), isEmpty);
    expect(await database.select(database.editions).get(), isEmpty);
    expect(await database.select(database.copies).get(), isEmpty);
    expect(await database.select(database.loans).get(), isEmpty);

    final work = await workRepository.createWork(
      title: 'Owned work',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
    );
    final editionId = (await database.select(database.editions).getSingle()).id;
    await expectLater(
      workRepository.addCopy(editionId, const CopyDraft(ownership: 'borrowed')),
      throwsA(isA<BorrowedCopyRequiresLoanException>()),
    );
    await expectLater(
      workRepository.addCopy(
        editionId,
        CopyDraft(
          borrowDraft: BorrowDraft(
            personName: 'Alex',
            startedOn: DateTime(2026, 6, 1),
          ),
        ),
      ),
      throwsA(isA<OwnedCopyCannotHaveLoanException>()),
    );
    await expectLater(
      workRepository.createWork(
        title: 'Owned copy with an invalid loan',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
        copy: CopyDraft(
          borrowDraft: BorrowDraft(
            personName: 'Alex',
            startedOn: DateTime(2026, 6, 1),
          ),
        ),
      ),
      throwsA(isA<OwnedCopyCannotHaveLoanException>()),
    );
    await expectLater(
      workRepository.addEdition(
        work.id,
        const EditionDraft(isbn: '9780306406157'),
        copy: const CopyDraft(ownership: 'borrowed'),
      ),
      throwsA(isA<BorrowedCopyRequiresLoanException>()),
    );
    expect(await database.select(database.editions).get(), hasLength(1));
    expect(await database.select(database.copies).get(), isEmpty);
    expect(await database.select(database.loans).get(), isEmpty);
  });

  test(
    'createWork rolls back when borrowed loan ID generation fails',
    () async {
      var generatedIds = 0;
      final failingRepository = DriftWorkRepository(
        database,
        idGenerator: () {
          generatedIds++;
          if (generatedIds == 4) {
            throw StateError('Loan ID generation failed.');
          }
          return 'generated-$generatedIds';
        },
        clock: () => now,
      );

      await expectLater(
        failingRepository.createWork(
          title: 'Atomic borrowed work',
          authors: [],
          genres: [],
          summary: '',
          edition: const EditionDraft(),
          copy: _borrowedCopy(),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await database.select(database.works).get(), isEmpty);
      expect(await database.select(database.editions).get(), isEmpty);
      expect(await database.select(database.copies).get(), isEmpty);
      expect(await database.select(database.loans).get(), isEmpty);
    },
  );

  test(
    'addCopy and addEdition roll back when borrowed loan insertion fails',
    () async {
      final work = await workRepository.createWork(
        title: 'Atomic work',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
      );
      final firstEditionId =
          (await database.select(database.editions).getSingle()).id;

      var addCopyIdCalls = 0;
      final failingCopyRepository = DriftWorkRepository(
        database,
        idGenerator: () {
          addCopyIdCalls++;
          if (addCopyIdCalls == 2) {
            throw StateError('Loan ID generation failed.');
          }
          return 'copy-$addCopyIdCalls';
        },
        clock: () => now,
      );
      await expectLater(
        failingCopyRepository.addCopy(firstEditionId, _borrowedCopy()),
        throwsA(isA<StateError>()),
      );
      expect(await database.select(database.copies).get(), isEmpty);
      expect(await database.select(database.loans).get(), isEmpty);

      var addEditionIdCalls = 0;
      final failingEditionRepository = DriftWorkRepository(
        database,
        idGenerator: () {
          addEditionIdCalls++;
          if (addEditionIdCalls == 3) {
            throw StateError('Loan ID generation failed.');
          }
          return 'edition-$addEditionIdCalls';
        },
        clock: () => now,
      );
      await expectLater(
        failingEditionRepository.addEdition(
          work.id,
          const EditionDraft(isbn: '9780306406157'),
          copy: _borrowedCopy(),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await database.select(database.editions).get(), hasLength(1));
      expect(await database.select(database.copies).get(), isEmpty);
      expect(await database.select(database.loans).get(), isEmpty);
    },
  );

  test(
    'returned borrowed copies remain readable and are not possessed',
    () async {
      final work = await workRepository.createWork(
        title: 'Returned borrowed work',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
        copy: _borrowedCopy(),
      );
      final loan = (await database.select(database.loans).getSingle()).id;

      await loanRepository.returnLoan(loan, DateTime(2026, 6, 15));
      final item = (await workRepository.watchLibraryItems().first).single;
      expect(item.rendu, isTrue);
      expect(item.empruntee, isFalse);
      expect(item.possede, isFalse);
      await expectLater(
        loanRepository.lendCopy(
          (await database.select(database.copies).getSingle()).id,
          'Sam',
          DateTime(2026, 6, 16),
        ),
        throwsA(isA<CopyNotOwnedException>()),
      );

      final reading = await DriftReadingRepository(
        database,
        clock: () => now,
      ).startReading(work.id, DateTime(2026, 6, 10));
      expect(reading.workId, work.id);
    },
  );

  test(
    'watchLibraryItems emits changes when a loan is lent and returned',
    () async {
      await workRepository.createWork(
        title: 'Observed lending',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(),
        copy: const CopyDraft(),
      );
      final iterator = StreamIterator<List<LibraryItem>>(
        workRepository.watchLibraryItems(),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.possede, isTrue);

      final copyId = (await database.select(database.copies).getSingle()).id;
      final loan = await loanRepository.lendCopy(
        copyId,
        'Alex',
        DateTime(2026, 6, 1),
        DateTime(2026, 6, 25),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.pretee, isTrue);
      expect(iterator.current.single.loanPersonNames, ['Alex']);
      expect(iterator.current.single.nextDueOn, DateTime.utc(2026, 6, 25));

      await loanRepository.returnLoan(loan.id, DateTime(2026, 6, 10));
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.pretee, isFalse);
      expect(iterator.current.single.possede, isTrue);
      await iterator.cancel();
    },
  );
}

CopyDraft _borrowedCopy() => CopyDraft(
  ownership: 'borrowed',
  borrowDraft: BorrowDraft(
    personName: '  Alex Martin ',
    startedOn: DateTime(2026, 6, 1, 23),
    dueOn: DateTime(2026, 6, 30, 18),
  ),
);
