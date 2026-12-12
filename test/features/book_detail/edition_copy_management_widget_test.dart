import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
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
    now = DateTime.utc(2026, 12, 12, 10);
    workRepository = DriftWorkRepository(database, clock: () => now);
    loanRepository = DriftLoanRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  void editionCopyWidgetTest(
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

  Future<({String workId, String editionId, String? copyId})> createBook(
    String title, {
    String isbn = '9780306406157',
    CopyDraft? copy,
    bool anotherEdition = false,
  }) async {
    final work = await workRepository.createWork(
      title: title,
      authors: [],
      genres: [],
      summary: '',
      edition: EditionDraft(
        isbn: isbn,
        publisher: 'Éditeur initial',
        pageCount: 240,
        language: 'fr',
        format: 'ebook',
        coverPath: 'cover.jpg',
      ),
      copy: copy,
    );
    final edition = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(work.id))).getSingle();
    if (anotherEdition) {
      await workRepository.addEdition(
        work.id,
        const EditionDraft(isbn: '9780306406164'),
      );
    }
    final copies = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).get();
    return (
      workId: work.id,
      editionId: edition.id,
      copyId: copies.firstOrNull?.id,
    );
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

  Future<void> chooseMenuAction(
    WidgetTester tester, {
    required int menuIndex,
    required String itemId,
    required String action,
  }) async {
    final visibleItem = menuIndex == 0
        ? find.text(Strings.edition).first
        : find.text(Strings.copyNumber(1));
    await tester.scrollUntilVisible(
      visibleItem,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        ValueKey(
          menuIndex == 0 ? 'edition-actions-$itemId' : 'copy-actions-$itemId',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(action).last);
    await tester.pumpAndSettle();
  }

  editionCopyWidgetTest(
    'edition and copy menus show prefilled forms and cancel without writes',
    (tester) async {
      final created = await createBook(
        'Fiche édition exemplaire',
        copy: const CopyDraft(
          purchasePriceCents: 1250,
          purchasePlace: 'Librairie initiale',
          condition: 'Bon état',
        ),
      );
      final originalEdition = await (database.select(
        database.editions,
      )..where((row) => row.id.equals(created.editionId))).getSingle();
      final originalCopy = await (database.select(
        database.copies,
      )..where((row) => row.id.equals(created.copyId!))).getSingle();
      await pumpApp(tester);
      await openDetail(tester, 'Fiche édition exemplaire');

      await chooseMenuAction(
        tester,
        menuIndex: 0,
        itemId: created.editionId,
        action: Strings.edit,
      );
      expect(find.text(Strings.editEditionTitle), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('book-isbn')))
            .controller!
            .text,
        '9780306406157',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('edition-publisher')),
            )
            .controller!
            .text,
        'Éditeur initial',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('edition-page-count')),
            )
            .controller!
            .text,
        '240',
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('edition-language')),
            )
            .controller!
            .text,
        'fr',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await chooseMenuAction(
        tester,
        menuIndex: 1,
        itemId: created.copyId!,
        action: Strings.edit,
      );
      expect(find.text(Strings.editCopyTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('copy-origin')), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('copy-condition')))
            .controller!
            .text,
        'Bon état',
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('copy-price')))
            .controller!
            .text,
        '12,50',
      );
      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();

      expect(
        (await (database.select(
          database.editions,
        )..where((row) => row.id.equals(created.editionId))).getSingle()),
        originalEdition,
      );
      expect(
        (await (database.select(
          database.copies,
        )..where((row) => row.id.equals(created.copyId!))).getSingle()),
        originalCopy,
      );
    },
  );

  editionCopyWidgetTest(
    'copy edit validates before writing and preserves active loan',
    (tester) async {
      final created = await createBook(
        'Copie avec prêt',
        copy: const CopyDraft(condition: 'État initial'),
      );
      final loan = await loanRepository.lendCopy(
        created.copyId!,
        'Camille',
        DateTime.utc(2026, 12, 1),
      );
      await pumpApp(tester);
      await openDetail(tester, 'Copie avec prêt');
      await chooseMenuAction(
        tester,
        menuIndex: 1,
        itemId: created.copyId!,
        action: Strings.edit,
      );
      final copyPrice = find.byKey(const ValueKey('copy-price'));
      await tester.enterText(copyPrice, '-3,00');
      await tester.enterText(
        find.byKey(const ValueKey('copy-condition')),
        'État modifié',
      );
      await tester.tap(find.byKey(const ValueKey('copy-dialog-save')));
      await tester.pumpAndSettle();

      expect(find.text(Strings.negativePrice), findsOneWidget);
      final unchangedCopy = await (database.select(
        database.copies,
      )..where((row) => row.id.equals(created.copyId!))).getSingle();
      expect(unchangedCopy.condition, 'État initial');
      expect(unchangedCopy.purchasePriceCents, isNull);

      await tester.enterText(copyPrice, '18,75');
      await tester.tap(find.byKey(const ValueKey('copy-dialog-save')));
      await tester.pumpAndSettle();

      final updatedCopy = await (database.select(
        database.copies,
      )..where((row) => row.id.equals(created.copyId!))).getSingle();
      expect(updatedCopy.condition, 'État modifié');
      expect(updatedCopy.purchasePriceCents, 1875);
      expect(updatedCopy.ownership, 'owned');
      expect(await database.select(database.loans).getSingle(), isNotNull);
      expect((await database.select(database.loans).getSingle()).id, loan.id);
    },
  );

  editionCopyWidgetTest(
    'edition edit rejects invalid ISBN and another active edition',
    (tester) async {
      final existing = await createBook('ISBN déjà utilisé');
      final edited = await createBook('ISBN à modifier', isbn: '9780306406164');
      final original = await (database.select(
        database.editions,
      )..where((row) => row.id.equals(edited.editionId))).getSingle();
      await pumpApp(tester);
      await openDetail(tester, 'ISBN à modifier');
      await chooseMenuAction(
        tester,
        menuIndex: 0,
        itemId: edited.editionId,
        action: Strings.edit,
      );
      final isbnField = find.byKey(const ValueKey('book-isbn'));

      await tester.enterText(isbnField, 'invalid');
      await tester.tap(find.byKey(const ValueKey('book-save')));
      await tester.pumpAndSettle();
      expect(find.text(Strings.invalidIsbn), findsOneWidget);
      expect(
        (await (database.select(
          database.editions,
        )..where((row) => row.id.equals(edited.editionId))).getSingle()).isbn,
        original.isbn,
      );

      await tester.enterText(isbnField, '9780306406157');
      await tester.tap(find.byKey(const ValueKey('book-save')));
      await tester.pumpAndSettle();
      expect(find.text(Strings.editionIsbnConflict), findsOneWidget);
      expect(
        (await (database.select(
          database.editions,
        )..where((row) => row.id.equals(edited.editionId))).getSingle()).isbn,
        original.isbn,
      );
      expect(existing.workId, isNot(edited.workId));

      await tester.enterText(isbnField, '9780306406164');
      await tester.enterText(
        find.byKey(const ValueKey('edition-publisher')),
        'Nouvel éditeur',
      );
      await tester.tap(find.byKey(const ValueKey('book-save')));
      await tester.pumpAndSettle();
      final savedEdition = await (database.select(
        database.editions,
      )..where((row) => row.id.equals(edited.editionId))).getSingle();
      expect(savedEdition.publisher, 'Nouvel éditeur');
      expect(savedEdition.isbn, '9780306406164');
    },
  );

  editionCopyWidgetTest(
    'copy deletion confirms, refuses an active loan, then offers undo',
    (tester) async {
      final created = await createBook(
        'Exemplaire avec prêt en cours',
        copy: const CopyDraft(),
      );
      final loan = await loanRepository.lendCopy(
        created.copyId!,
        'Alex',
        DateTime.utc(2026, 12, 1),
      );
      await pumpApp(tester);
      await openDetail(tester, 'Exemplaire avec prêt en cours');

      await chooseMenuAction(
        tester,
        menuIndex: 1,
        itemId: created.copyId!,
        action: Strings.remove,
      );
      expect(find.text(Strings.confirmDeleteCopy), findsOneWidget);
      await tester.tap(find.text(Strings.remove).last);
      await tester.pumpAndSettle();
      expect(find.text(Strings.copyHasActiveLoan), findsOneWidget);
      expect(
        (await (database.select(
              database.copies,
            )..where((row) => row.id.equals(created.copyId!))).getSingle())
            .deletedAt,
        isNull,
      );

      await loanRepository.returnLoan(loan.id, DateTime.utc(2026, 12, 12));
      await tester.pump(const Duration(seconds: 7));
      await chooseMenuAction(
        tester,
        menuIndex: 1,
        itemId: created.copyId!,
        action: Strings.remove,
      );
      expect(find.text(Strings.confirmDeleteCopy), findsOneWidget);
      await tester.tap(find.text(Strings.remove).last);
      await tester.pumpAndSettle();
      expect(find.text(Strings.copyDeleted), findsOneWidget);
      expect(find.text(Strings.cancel), findsOneWidget);
      expect(
        (await (database.select(
              database.copies,
            )..where((row) => row.id.equals(created.copyId!))).getSingle())
            .deletedAt,
        isNotNull,
      );
      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();
      expect(find.text(Strings.copyRestored), findsOneWidget);
      expect(
        (await (database.select(
              database.copies,
            )..where((row) => row.id.equals(created.copyId!))).getSingle())
            .deletedAt,
        isNull,
      );
    },
  );

  editionCopyWidgetTest(
    'edition deletion confirms its copy count and can be undone',
    (tester) async {
      final created = await createBook(
        'Édition avec exemplaire',
        copy: const CopyDraft(),
        anotherEdition: true,
      );
      await pumpApp(tester);
      await openDetail(tester, 'Édition avec exemplaire');

      await chooseMenuAction(
        tester,
        menuIndex: 0,
        itemId: created.editionId,
        action: Strings.remove,
      );
      expect(find.text(Strings.confirmDeleteEdition(1)), findsOneWidget);
      await tester.tap(find.text(Strings.remove).last);
      await tester.pumpAndSettle();
      expect(find.text(Strings.editionDeleted(1)), findsOneWidget);
      expect(
        (await (database.select(
              database.editions,
            )..where((row) => row.id.equals(created.editionId))).getSingle())
            .deletedAt,
        isNotNull,
      );
      expect(
        (await (database.select(
              database.copies,
            )..where((row) => row.id.equals(created.copyId!))).getSingle())
            .deletedAt,
        isNotNull,
      );

      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();
      expect(find.text(Strings.editionRestored), findsOneWidget);
      expect(
        (await (database.select(
              database.editions,
            )..where((row) => row.id.equals(created.editionId))).getSingle())
            .deletedAt,
        isNull,
      );
      expect(
        (await (database.select(
              database.copies,
            )..where((row) => row.id.equals(created.copyId!))).getSingle())
            .deletedAt,
        isNull,
      );
    },
  );

  editionCopyWidgetTest(
    'last active edition refusal explains to delete the book',
    (tester) async {
      final created = await createBook('Livre avec une seule édition');
      await pumpApp(tester);
      await openDetail(tester, 'Livre avec une seule édition');
      await chooseMenuAction(
        tester,
        menuIndex: 0,
        itemId: created.editionId,
        action: Strings.remove,
      );
      expect(find.text(Strings.confirmDeleteEdition(0)), findsOneWidget);
      await tester.tap(find.text(Strings.remove).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.lastEditionCannotBeDeleted), findsOneWidget);
      expect(
        (await (database.select(
              database.editions,
            )..where((row) => row.id.equals(created.editionId))).getSingle())
            .deletedAt,
        isNull,
      );
    },
  );

  editionCopyWidgetTest(
    'edition deletion refusal explains that a loan must be returned',
    (tester) async {
      final created = await createBook(
        'Édition prêtée',
        copy: const CopyDraft(),
        anotherEdition: true,
      );
      await loanRepository.lendCopy(
        created.copyId!,
        'Alex',
        DateTime.utc(2026, 12, 1),
      );
      await pumpApp(tester);
      await openDetail(tester, 'Édition prêtée');
      await chooseMenuAction(
        tester,
        menuIndex: 0,
        itemId: created.editionId,
        action: Strings.remove,
      );
      await tester.tap(find.text(Strings.remove).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.editionHasActiveLoan), findsOneWidget);
      expect(
        (await (database.select(
              database.editions,
            )..where((row) => row.id.equals(created.editionId))).getSingle())
            .deletedAt,
        isNull,
      );
    },
  );
}
