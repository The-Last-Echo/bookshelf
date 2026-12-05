import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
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
    expect(await database.select(database.works).get(), hasLength(1));
    await tester.tap(find.text(Strings.addAnyway));
    await tester.pumpAndSettle();
    expect(await database.select(database.works).get(), hasLength(2));
  });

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
