import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;
  late DateTime today;
  late DriftWorkRepository workRepository;
  late DriftLoanRepository loanRepository;

  setUp(() {
    database = AppDatabase.forTesting();
    today = DateTime.utc(2026, 12, 6);
    workRepository = DriftWorkRepository(database, clock: () => today);
    loanRepository = DriftLoanRepository(database, clock: () => today);
  });

  tearDown(() async {
    await database.close();
  });

  void possessionWidgetTest(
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

  Future<void> pumpLibrary(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          clockProvider.overrideWithValue(() => today),
        ],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> createMixedWorkWithLoans() async {
    final work = await workRepository.createWork(
      title: 'Œuvre mixte',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406157'),
      copy: const CopyDraft(),
    );
    final edition = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(work.id))).getSingle();
    final ownedCopy = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).getSingle();
    await workRepository.addCopy(
      edition.id,
      CopyDraft(
        ownership: 'borrowed',
        borrowDraft: BorrowDraft(
          personName: 'Béatrice',
          startedOn: today.subtract(const Duration(days: 3)),
          dueOn: today,
        ),
      ),
    );
    await loanRepository.lendCopy(
      ownedCopy.id,
      'Alice',
      today.subtract(const Duration(days: 5)),
      today.subtract(const Duration(days: 1)),
    );
  }

  Future<void> createReturnedWork() async {
    final work = await workRepository.createWork(
      title: 'Œuvre rendue',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406164'),
      copy: CopyDraft(
        ownership: 'borrowed',
        borrowDraft: BorrowDraft(
          personName: 'Camille',
          startedOn: today.subtract(const Duration(days: 4)),
        ),
      ),
    );
    final edition = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(work.id))).getSingle();
    final copy = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).getSingle();
    final loan = await (database.select(
      database.loans,
    )..where((row) => row.copyId.equals(copy.id))).getSingle();
    expect(copy.ownership, 'borrowed');
    await loanRepository.returnLoan(loan.id, today);
  }

  possessionWidgetTest(
    'possession badges respect priority and display due dates',
    (tester) async {
      await createMixedWorkWithLoans();
      await createReturnedWork();
      await pumpLibrary(tester);

      expect(find.text(Strings.overdueLoan), findsOneWidget);
      expect(
        find.text(
          Strings.lentBadge('Alice', today.subtract(const Duration(days: 1))),
        ),
        findsOneWidget,
      );
      expect(find.text(Strings.borrowedBadge('Béatrice', today)), findsNothing);
      expect(find.text(Strings.loanReturned), findsOneWidget);
      expect(find.byType(Chip), findsNWidgets(3));
    },
  );

  possessionWidgetTest('possession filter updates active chips and reset', (
    tester,
  ) async {
    await createMixedWorkWithLoans();
    await createReturnedWork();
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        ValueKey('filter-possession-${LibraryPossessionFlag.pretee.name}'),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text('Œuvre mixte'), findsOneWidget);
    expect(find.text('Œuvre rendue'), findsNothing);
    expect(
      find.byKey(const ValueKey('active-possession-pretee')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-reset')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('active-possession-pretee')),
      findsNothing,
    );
    expect(find.text('Œuvre mixte'), findsOneWidget);
    expect(find.text('Œuvre rendue'), findsOneWidget);
  });

  possessionWidgetTest('a loan due today is not marked overdue', (
    tester,
  ) async {
    final work = await workRepository.createWork(
      title: 'Retour prévu aujourd’hui',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: const CopyDraft(),
    );
    final edition = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(work.id))).getSingle();
    final copy = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).getSingle();
    await loanRepository.lendCopy(
      copy.id,
      'Benoît',
      today.subtract(const Duration(days: 1)),
      today,
    );
    await pumpLibrary(tester);

    expect(
      find.descendant(
        of: find.byType(Chip),
        matching: find.text(Strings.overdueLoan),
      ),
      findsNothing,
    );
    expect(find.text(Strings.lentBadge('Benoît', today)), findsOneWidget);
  });
}
