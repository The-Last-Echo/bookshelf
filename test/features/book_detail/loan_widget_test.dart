import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/loan.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;
  late DateTime now;
  late DriftWorkRepository workRepository;
  late DriftLoanRepository loanRepository;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime(2026, 12, 6, 10);
    workRepository = DriftWorkRepository(database, clock: () => now);
    loanRepository = DriftLoanRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  void loanWidgetTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  Future<String> createOwnedWork(
    String title, {
    DateTime? startedOn,
    DateTime? dueOn,
    String? personName,
  }) async {
    final work = await workRepository.createWork(
      title: title,
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: const CopyDraft(),
    );
    if (personName != null) {
      final edition = await (database.select(
        database.editions,
      )..where((row) => row.workId.equals(work.id))).getSingle();
      final copy = await (database.select(
        database.copies,
      )..where((row) => row.editionId.equals(edition.id))).getSingle();
      await loanRepository.lendCopy(
        copy.id,
        personName,
        startedOn ?? DateTime.utc(now.year, now.month, now.day),
        dueOn,
      );
    }
    return work.id;
  }

  Future<String> createBorrowedWork(
    String title, {
    String personName = 'Morgan',
    DateTime? startedOn,
  }) async {
    final work = await workRepository.createWork(
      title: title,
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: CopyDraft(
        ownership: 'borrowed',
        borrowDraft: BorrowDraft(
          personName: personName,
          startedOn: startedOn ?? DateTime.utc(now.year, now.month, now.day),
        ),
      ),
    );
    return work.id;
  }

  Future<String> onlyCopyIdForWork(String workId) async {
    final edition = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(workId))).getSingle();
    final copy = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).getSingle();
    return copy.id;
  }

  Future<Loan> onlyLoanForWork(String workId) async {
    final loans = await loanRepository.watchLoansForWork(workId).first;
    return loans.single;
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDetail(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  Future<void> openLendDialog(WidgetTester tester, String copyId) async {
    await tester.tap(find.byKey(ValueKey('lend-copy-$copyId')));
    await tester.pumpAndSettle();
  }

  Future<void> confirmLoanDialog(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('loan-confirm')));
    await tester.pumpAndSettle();
  }

  Future<void> selectCalendarDay(WidgetTester tester, int day) async {
    await tester.tap(find.text('$day').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();
  }

  Future<void> saveAddBook(WidgetTester tester) async {
    final saveButton = find.byKey(const ValueKey('book-save'));
    await tester.scrollUntilVisible(
      saveButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
  }

  loanWidgetTest('lending a copy updates its situation and history', (
    tester,
  ) async {
    final workId = await createOwnedWork('Livre à prêter');
    final copyId = await onlyCopyIdForWork(workId);
    await pumpApp(tester);
    await openDetail(tester, 'Livre à prêter');
    await openLendDialog(tester, copyId);
    await tester.enterText(
      find.byKey(const ValueKey('loan-person-name')),
      ' Alice ',
    );
    await confirmLoanDialog(tester);

    expect(
      find.textContaining('Prêté à Alice depuis le 6 décembre 2026'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text(Strings.loanHistory),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(Strings.loanHistory), findsOneWidget);
    expect(find.text('Prêté à Alice'), findsWidgets);
    expect(await database.select(database.loans).get(), hasLength(1));
  });

  loanWidgetTest('loan date defaults use the local day of a UTC clock', (
    tester,
  ) async {
    now = DateTime.utc(2026, 12, 6, 12);
    final workId = await createOwnedWork('Horloge UTC');
    final copyId = await onlyCopyIdForWork(workId);
    await pumpApp(tester);
    await openDetail(tester, 'Horloge UTC');
    await openLendDialog(tester, copyId);

    final localNow = now.toLocal();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('loan-start-date')),
        matching: find.text(
          Strings.formatDate(
            DateTime(localNow.year, localNow.month, localNow.day),
          ),
        ),
      ),
      findsOneWidget,
    );
  });

  loanWidgetTest(
    'empty name, future start and due date before start show errors',
    (tester) async {
      final workId = await createOwnedWork('Livre avec dates invalides');
      final edition = await (database.select(
        database.editions,
      )..where((row) => row.workId.equals(workId))).getSingle();
      final copy = await (database.select(
        database.copies,
      )..where((row) => row.editionId.equals(edition.id))).getSingle();
      await pumpApp(tester);
      await openDetail(tester, 'Livre avec dates invalides');

      await openLendDialog(tester, copy.id);
      await confirmLoanDialog(tester);
      expect(find.text(Strings.loanPersonRequired), findsOneWidget);
      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();

      await openLendDialog(tester, copy.id);
      await tester.tap(find.byKey(const ValueKey('loan-start-date')));
      await tester.pumpAndSettle();
      await selectCalendarDay(tester, 7);
      await tester.enterText(
        find.byKey(const ValueKey('loan-person-name')),
        'Élodie',
      );
      await confirmLoanDialog(tester);
      expect(find.text(Strings.loanStartDateInFuture), findsOneWidget);
      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();

      await openLendDialog(tester, copy.id);
      await tester.enterText(
        find.byKey(const ValueKey('loan-person-name')),
        'Élodie',
      );
      await tester.tap(find.byKey(const ValueKey('loan-due-date')));
      await tester.pumpAndSettle();
      await selectCalendarDay(tester, 5);
      await confirmLoanDialog(tester);
      expect(find.text(Strings.loanDueDateBeforeStart), findsOneWidget);
      expect(await database.select(database.loans).get(), isEmpty);
    },
  );

  loanWidgetTest('return date validation and due-date editing work', (
    tester,
  ) async {
    final workId = await createOwnedWork(
      'Livre à rendre',
      personName: 'Nina',
      startedOn: DateTime.utc(2026, 12, 5),
    );
    final loan = await onlyLoanForWork(workId);
    await pumpApp(tester);
    await openDetail(tester, 'Livre à rendre');

    await tester.ensureVisible(find.byKey(ValueKey('return-loan-${loan.id}')));
    await tester.tap(find.byKey(ValueKey('return-loan-${loan.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-return-date')));
    await tester.pumpAndSettle();
    await selectCalendarDay(tester, 4);
    await confirmLoanDialog(tester);
    expect(find.text(Strings.loanReturnDateBeforeStart), findsOneWidget);
    await tester.tap(find.text(Strings.cancel));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(ValueKey('edit-due-date-${loan.id}')),
    );
    await tester.tap(find.byKey(ValueKey('edit-due-date-${loan.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('loan-due-date')));
    await tester.pumpAndSettle();
    await selectCalendarDay(tester, 7);
    await confirmLoanDialog(tester);
    expect(find.textContaining('à rendre le 7 décembre 2026'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('return-loan-${loan.id}')));
    await tester.pumpAndSettle();
    await confirmLoanDialog(tester);
    expect(find.text('Rendu le 6 décembre 2026'), findsWidgets);
    expect(find.byKey(ValueKey('edit-due-date-${loan.id}')), findsNothing);
  });

  loanWidgetTest('an overdue loan is clearly marked in the detail', (
    tester,
  ) async {
    await createOwnedWork(
      'Prêt en retard',
      personName: 'Alice',
      startedOn: DateTime.utc(2026, 12, 1),
      dueOn: DateTime.utc(2026, 12, 5),
    );
    await pumpApp(tester);
    await openDetail(tester, 'Prêt en retard');
    expect(
      find.descendant(
        of: find.byType(Chip),
        matching: find.text(Strings.overdueLoan),
      ),
      findsOneWidget,
    );
  });

  loanWidgetTest('previously used names are offered as suggestions', (
    tester,
  ) async {
    final previousWorkId = await createOwnedWork(
      'Livre précédent',
      personName: 'Camille',
    );
    final newWorkId = await createOwnedWork('Livre suivant');
    final previousLoan = await onlyLoanForWork(previousWorkId);
    final newCopyId = await onlyCopyIdForWork(newWorkId);
    await pumpApp(tester);
    await openDetail(tester, 'Livre suivant');
    await openLendDialog(tester, newCopyId);
    await tester.enterText(
      find.byKey(const ValueKey('loan-person-name')),
      'Cam',
    );
    await tester.pumpAndSettle();
    expect(find.text('Camille'), findsOneWidget);
    await tester.tap(find.text('Camille'));
    await tester.pumpAndSettle();
    await confirmLoanDialog(tester);

    expect(
      (await database.select(database.loans).get()).where(
        (row) => row.id != previousLoan.id,
      ),
      hasLength(1),
    );
  });

  loanWidgetTest('a lent loan can be deleted after confirmation', (
    tester,
  ) async {
    final workId = await createOwnedWork(
      'Livre à supprimer',
      personName: 'Sacha',
    );
    final loan = await onlyLoanForWork(workId);
    await pumpApp(tester);
    await openDetail(tester, 'Livre à supprimer');
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('delete-loan-${loan.id}')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(ValueKey('delete-loan-${loan.id}')));
    await tester.pumpAndSettle();
    expect(find.text(Strings.confirmDeleteLoanTitle), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-loan')));
    await tester.pumpAndSettle();

    expect(find.text(Strings.loanHistory), findsNothing);
    expect(find.text(Strings.copyOwned), findsOneWidget);
    expect(
      (await database.select(database.loans).getSingle()).deletedAt,
      isNotNull,
    );
  });

  loanWidgetTest(
    'borrowed loans cannot be deleted and returned copies remain readable',
    (tester) async {
      final workId = await createBorrowedWork('Livre emprunté');
      final loan = await onlyLoanForWork(workId);
      await pumpApp(tester);
      await openDetail(tester, 'Livre emprunté');

      expect(find.byKey(ValueKey('delete-loan-${loan.id}')), findsNothing);
      expect(find.text(Strings.returnBorrowedCopy), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('return-loan-${loan.id}')));
      await tester.pumpAndSettle();
      await confirmLoanDialog(tester);

      expect(find.textContaining(Strings.loanStatusReturnedOn), findsWidgets);
      expect(find.byKey(ValueKey('delete-loan-${loan.id}')), findsNothing);
      expect(find.text(Strings.returnBorrowedCopy), findsNothing);
      await tester.tap(find.byKey(const ValueKey('reading-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.confirm).last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reading-in-progress-status')),
        findsOneWidget,
      );
    },
  );

  loanWidgetTest(
    'adding a borrowed book requires a name and hides purchase fields',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip(Strings.addBook));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('book-title')),
        'Nouveau livre emprunté',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('copy-origin')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('copy-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.borrowedOrigin).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.purchase), findsNothing);
      await saveAddBook(tester);
      expect(find.text(Strings.loanPersonRequired), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('borrow-person-name')),
        'Ariane',
      );
      await saveAddBook(tester);

      expect(
        await database
            .select(database.copies)
            .getSingle()
            .then((c) => c.ownership),
        'borrowed',
      );
      expect(await database.select(database.loans).get(), hasLength(1));
      await openDetail(tester, 'Nouveau livre emprunté');
      expect(find.textContaining('Emprunté à Ariane'), findsWidgets);
    },
  );

  loanWidgetTest(
    'adding a borrowed copy to an existing book creates its loan',
    (tester) async {
      await createOwnedWork('Livre existant');
      await pumpApp(tester);
      await openDetail(tester, 'Livre existant');
      await tester.tap(find.text(Strings.addCopy));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('copy-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.borrowedOrigin).last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('borrow-person-name')),
        'Lou',
      );
      await tester.tap(find.byKey(const ValueKey('copy-dialog-save')));
      await tester.pumpAndSettle();

      expect(await database.select(database.copies).get(), hasLength(2));
      expect(await database.select(database.loans).get(), hasLength(1));
      expect(find.textContaining('Emprunté à Lou'), findsWidgets);
    },
  );

  loanWidgetTest(
    'duplicate ISBN can add a borrowed copy to the existing book',
    (tester) async {
      final existing = await workRepository.createWork(
        title: 'Livre avec ISBN',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(isbn: '9780306406157'),
        copy: const CopyDraft(),
      );
      await pumpApp(tester);
      await tester.tap(find.byTooltip(Strings.addBook));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('book-title')),
        'Autre livre',
      );
      await tester.enterText(
        find.byKey(const ValueKey('book-isbn')),
        '9780306406157',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('copy-origin')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('copy-origin')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.borrowedOrigin).last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('borrow-person-name')),
        'Noé',
      );
      await saveAddBook(tester);
      await tester.tap(find.text(Strings.addCopyToThisBook));
      await tester.pumpAndSettle();

      final editions = await (database.select(
        database.editions,
      )..where((row) => row.workId.equals(existing.id))).get();
      expect(editions, hasLength(1));
      expect(await database.select(database.copies).get(), hasLength(2));
      expect(await database.select(database.loans).get(), hasLength(1));
      expect(find.textContaining('Emprunté à Noé'), findsWidgets);
    },
  );

  loanWidgetTest('adding another edition can include a borrowed copy', (
    tester,
  ) async {
    await createOwnedWork('Livre avec nouvelle édition');
    await pumpApp(tester);
    await openDetail(tester, 'Livre avec nouvelle édition');
    await tester.scrollUntilVisible(
      find.text(Strings.addEdition),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(Strings.addEdition));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.addCopyWithEdition));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('copy-origin')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.borrowedOrigin).last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('borrow-person-name')),
      'Salomé',
    );
    await saveAddBook(tester);

    expect(await database.select(database.editions).get(), hasLength(2));
    expect(await database.select(database.copies).get(), hasLength(2));
    expect(await database.select(database.loans).get(), hasLength(1));
  });
}
