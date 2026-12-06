import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting();
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    final saveButton = find.byKey(const ValueKey('book-save'));
    await tester.scrollUntilVisible(
      saveButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
  }

  void bookshelfWidgetTest(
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

  bookshelfWidgetTest('application starts with bottom navigation', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    expect(find.text(Strings.library), findsWidgets);
    expect(find.byIcon(Icons.bar_chart), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();

    expect(find.text(Strings.statistics), findsWidgets);
  });

  bookshelfWidgetTest('empty title shows an error and does not save', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip(Strings.addBook));
    await tester.pumpAndSettle();
    await tapSave(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('book-title')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text(Strings.titleRequired), findsOneWidget);
    expect(await database.select(database.works).get(), isEmpty);
  });

  bookshelfWidgetTest('title alone is saved and visible in the library', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip(Strings.addBook));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book-title')),
      'Le livre du test',
    );
    await tapSave(tester);

    expect(find.text('Le livre du test'), findsOneWidget);
    expect(await database.select(database.works).get(), hasLength(1));
    expect(await database.select(database.editions).get(), hasLength(1));
    expect(await database.select(database.copies).get(), hasLength(1));
    final work = await database.select(database.works).getSingle();
    final edition = await database.select(database.editions).getSingle();
    final copy = await database.select(database.copies).getSingle();
    expect(work.summary, isNull);
    expect(edition.publisher, isNull);
    expect(edition.pageCount, isNull);
    expect(edition.language, isNull);
    expect(edition.coverPath, isNull);
    expect(copy.purchaseDate, isNull);
    expect(copy.purchasePriceCents, isNull);
    expect(copy.purchasePlace, isNull);
    expect(copy.condition, isNull);
    expect(copy.ownership, 'owned');
  });

  bookshelfWidgetTest('invalid ISBN shows a clear validation message', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip(Strings.addBook));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book-title')),
      'Titre valide',
    );
    await tester.enterText(
      find.byKey(const ValueKey('book-isbn')),
      '9780306406158',
    );
    await tapSave(tester);

    expect(find.text(Strings.invalidIsbn), findsOneWidget);
    expect(await database.select(database.works).get(), isEmpty);
  });

  bookshelfWidgetTest('duplicate ISBN asks for confirmation before saving', (
    WidgetTester tester,
  ) async {
    final repository = DriftWorkRepository(database);
    await repository.createWork(
      title: 'Livre existant',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(
        isbn: '9780306406157',
        publisher: '',
        pageCount: 0,
        language: '',
        coverPath: '',
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.byTooltip(Strings.addBook));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book-title')),
      'Nouveau titre',
    );
    await tester.enterText(
      find.byKey(const ValueKey('book-isbn')),
      '9780306406157',
    );
    await tapSave(tester);

    expect(find.text(Strings.duplicateIsbnTitle), findsOneWidget);
    expect(find.text(Strings.addAnyway), findsOneWidget);
    expect(find.text(Strings.addCopyToThisBook), findsOneWidget);
    expect(find.text(Strings.cancel), findsOneWidget);
    expect(await database.select(database.works).get(), hasLength(1));
    await tester.tap(find.text(Strings.addAnyway));
    await tester.pumpAndSettle();
    expect(await database.select(database.works).get(), hasLength(2));
  });

  bookshelfWidgetTest('library item opens its book detail', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(database).createWork(
      title: 'Fiche à ouvrir',
      authors: ['Un auteur'],
      genres: ['Roman'],
      summary: 'Un résumé de test',
    );
    await pumpApp(tester);

    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();

    expect(find.text(Strings.bookDetail), findsOneWidget);
    expect(find.text('• Un auteur'), findsOneWidget);
    expect(find.text('• Roman'), findsOneWidget);
    expect(find.text(Strings.summary), findsOneWidget);
    expect(find.text('Un résumé de test'), findsOneWidget);
  });

  bookshelfWidgetTest('title-only detail does not show zero values', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(database)
        .createWork(title: 'Titre seul', authors: [], genres: [], summary: '');
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsNothing);
    expect(find.text('${Strings.pageCountLabel} :'), findsNothing);
    expect(find.text('${Strings.price} :'), findsNothing);
  });

  bookshelfWidgetTest('complete book detail labels every populated field', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(database).createWork(
      title: 'Livre complet',
      authors: ['Auteur'],
      genres: ['Roman'],
      summary: 'Résumé renseigné',
      edition: const EditionDraft(
        isbn: '9780306406157',
        publisher: 'Éditeur',
        pageCount: 250,
        language: 'Français',
      ),
      copy: CopyDraft(
        ownership: 'owned',
        purchaseDate: DateTime.utc(2026, 1, 2),
        purchasePriceCents: 1250,
        purchasePlace: 'Librairie',
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();

    expect(find.text(Strings.authors), findsOneWidget);
    expect(find.text(Strings.genres), findsOneWidget);
    expect(find.text(Strings.summary), findsOneWidget);
    expect(find.text('${Strings.isbnLabel} : 9780306406157'), findsOneWidget);
    expect(find.text('${Strings.publisher} : Éditeur'), findsOneWidget);
    expect(find.text('${Strings.pageCountLabel} : 250'), findsOneWidget);
    expect(find.text('${Strings.language} : Français'), findsOneWidget);
    expect(
      find.text('${Strings.purchasedOn} : 2 janvier 2026'),
      findsOneWidget,
    );
    expect(find.text('${Strings.price} : 12,50 €'), findsOneWidget);
    expect(find.text('${Strings.purchasePlace} : Librairie'), findsOneWidget);
  });

  bookshelfWidgetTest('title-only detail shows no information labels', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(database).createWork(
      title: 'Titre seulement',
      authors: [],
      genres: [],
      summary: null,
    );
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();

    for (final label in [
      Strings.authors,
      Strings.genres,
      Strings.summary,
      Strings.edition,
      Strings.isbnLabel,
      Strings.publisher,
      Strings.pageCountLabel,
      Strings.language,
      Strings.purchasedOn,
      Strings.price,
      Strings.purchasePlace,
    ]) {
      expect(
        find.text(label),
        findsNothing,
        reason: 'Unexpected label: $label',
      );
    }
  });

  bookshelfWidgetTest('editing a title updates the library item', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(
      database,
    ).createWork(title: 'Ancien titre', authors: [], genres: [], summary: '');
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Strings.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book-title')),
      'Titre modifié',
    );
    await tester.tap(find.byKey(const ValueKey('book-save')));
    await tester.pumpAndSettle();

    expect(find.text('Titre modifié'), findsOneWidget);
    expect(find.text('Ancien titre'), findsNothing);
  });

  bookshelfWidgetTest(
    'deleting a book requires confirmation and can be undone',
    (WidgetTester tester) async {
      final work = await DriftWorkRepository(database).createWork(
        title: 'Livre à supprimer',
        authors: [],
        genres: [],
        summary: '',
      );
      await pumpApp(tester);
      await tester.tap(find.text(work.title));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(Strings.deleteBook));
      await tester.pumpAndSettle();

      expect(find.text(Strings.confirmDeleteBook), findsOneWidget);
      await tester.tap(find.text(Strings.deleteBook).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.bookDeleted), findsOneWidget);
      expect(find.text(work.title), findsNothing);
      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();

      expect(find.text(work.title), findsOneWidget);
      expect(
        (await database.select(database.works).getSingle()).deletedAt,
        isNull,
      );
    },
  );

  bookshelfWidgetTest('deleted-book message disappears after six seconds', (
    WidgetTester tester,
  ) async {
    final work = await DriftWorkRepository(database).createWork(
      title: 'Livre supprimé après délai',
      authors: [],
      genres: [],
      summary: null,
    );
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Strings.deleteBook));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.deleteBook).last);
    await tester.pumpAndSettle();

    expect(find.text(Strings.bookDeleted), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(Strings.bookDeleted), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(Strings.bookDeleted), findsNothing);
  });

  bookshelfWidgetTest('a second copy can be added from the detail', (
    WidgetTester tester,
  ) async {
    final repository = DriftWorkRepository(database);
    final work = await repository.createWork(
      title: 'Deux exemplaires',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406157', publisher: 'Éditeur'),
      copy: const CopyDraft(ownership: 'owned'),
    );
    await pumpApp(tester);
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.addCopy));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('copy-price')), '12,50');
    await tester.enterText(
      find.byKey(const ValueKey('copy-place')),
      'Librairie',
    );
    await tester.tap(find.text(Strings.saveBook));
    await tester.pumpAndSettle();

    expect(await database.select(database.copies).get(), hasLength(2));
    expect(find.text('${Strings.price} : 12,50 €'), findsOneWidget);
    expect(find.text('${Strings.purchasePlace} : Librairie'), findsOneWidget);
  });

  bookshelfWidgetTest(
    'duplicate ISBN offers adding a copy to the existing book',
    (WidgetTester tester) async {
      final repository = DriftWorkRepository(database);
      await repository.createWork(
        title: 'Livre avec ISBN',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(isbn: '9780306406157'),
        copy: const CopyDraft(ownership: 'owned'),
      );
      await pumpApp(tester);
      await tester.tap(find.byTooltip(Strings.addBook));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('book-title')),
        'Livre dupliqué',
      );
      await tester.enterText(
        find.byKey(const ValueKey('book-isbn')),
        '9780306406157',
      );
      await tapSave(tester);

      expect(find.text(Strings.addCopyToThisBook), findsOneWidget);
      await tester.tap(find.text(Strings.addCopyToThisBook));
      await tester.pumpAndSettle();

      expect(await database.select(database.works).get(), hasLength(1));
      expect(await database.select(database.copies).get(), hasLength(2));
      expect(find.text(Strings.bookDetail), findsOneWidget);
    },
  );

  bookshelfWidgetTest('search filters the library', (
    WidgetTester tester,
  ) async {
    final repository = DriftWorkRepository(database);
    await repository.createWork(
      title: 'La montagne bleue',
      authors: [],
      genres: [],
      summary: '',
    );
    await repository.createWork(
      title: 'Le jardin secret',
      authors: [],
      genres: [],
      summary: '',
    );
    await pumpApp(tester);

    await tester.enterText(
      find.byKey(const ValueKey('library-search')),
      'montagne',
    );
    await tester.pumpAndSettle();

    expect(find.text('La montagne bleue'), findsOneWidget);
    expect(find.text('Le jardin secret'), findsNothing);
  });

  bookshelfWidgetTest('empty library shows its message and add button', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester);

    expect(find.text(Strings.emptyLibrary), findsOneWidget);
    expect(find.text(Strings.addBook), findsOneWidget);
  });
}
