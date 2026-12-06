import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_collection_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository workRepository;
  late DriftCollectionRepository collectionRepository;

  setUp(() {
    database = AppDatabase.forTesting();
    workRepository = DriftWorkRepository(database);
    collectionRepository = DriftCollectionRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpLibrary(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  void collectionWidgetTest(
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

  collectionWidgetTest(
    'collections screen creates, renames, soft-deletes and restores a collection',
    (tester) async {
      await pumpLibrary(tester);
      await tester.tap(
        find.byKey(const ValueKey('library-collections-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text(Strings.noCollections), findsOneWidget);

      await tester.tap(find.text(Strings.createCollection));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-name-field')),
        '  Favoris  ',
      );
      await tester.tap(find.byKey(const ValueKey('collection-name-save')));
      await tester.pumpAndSettle();
      expect(find.text('Favoris'), findsOneWidget);

      await tester.tap(find.byTooltip(Strings.renameCollection));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-name-field')),
        'À lire',
      );
      await tester.tap(find.byKey(const ValueKey('collection-name-save')));
      await tester.pumpAndSettle();
      expect(find.text('À lire'), findsOneWidget);

      await tester.tap(find.byTooltip(Strings.deleteCollection));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, Strings.deleteCollection),
      );
      await tester.pumpAndSettle();
      expect(find.text(Strings.collectionDeleted), findsOneWidget);
      expect(find.text('À lire'), findsNothing);

      await tester.tap(find.text(Strings.cancel));
      await tester.pumpAndSettle();
      expect(find.text('À lire'), findsOneWidget);
    },
  );

  collectionWidgetTest(
    'collection creation reports a duplicate normalized name',
    (tester) async {
      await collectionRepository.createCollection('Été');
      await pumpLibrary(tester);
      await tester.tap(
        find.byKey(const ValueKey('library-collections-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(Strings.createCollection));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-name-field')),
        'ete',
      );
      await tester.tap(find.byKey(const ValueKey('collection-name-save')));
      await tester.pumpAndSettle();

      expect(find.text(Strings.collectionNameAlreadyUsed), findsOneWidget);
      expect(find.text('Été'), findsOneWidget);
    },
  );

  collectionWidgetTest(
    'book detail assigns existing and new collections and collection opens its works',
    (tester) async {
      final work = await workRepository.createWork(
        title: 'Livre classé',
        authors: [],
        genres: [],
        summary: null,
        edition: const EditionDraft(),
      );
      final existing = await collectionRepository.createCollection('Favoris');
      await pumpLibrary(tester);
      await tester.tap(find.text(work.title));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('book-add-to-collection')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-add-to-collection')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(CheckboxListTile, 'Favoris'));
      await tester.tap(find.byKey(const ValueKey('collection-selection-save')));
      await tester.pumpAndSettle();
      expect(find.text('Favoris'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('book-add-to-collection')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-add-to-collection')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('collection-create-from-work')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('collection-new-name-field')),
        'À lire',
      );
      await tester.tap(
        find.widgetWithText(FilledButton, Strings.createCollection),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('collection-selection-save')));
      await tester.pumpAndSettle();
      expect(find.text('À lire'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('library-collections-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      expect(find.text(work.title), findsOneWidget);

      final assignedIds =
          (await collectionRepository.watchCollectionsForWork(work.id).first)
              .map((collection) => collection.id)
              .toSet();
      expect(assignedIds, containsAll({existing.id}));
      expect(assignedIds, hasLength(2));
    },
  );

  collectionWidgetTest(
    'collection filter matches works and empty collection has an explicit state',
    (tester) async {
      final matchingWork = await workRepository.createWork(
        title: 'Dans la collection',
        authors: [],
        genres: [],
        summary: null,
      );
      await workRepository.createWork(
        title: 'Hors collection',
        authors: [],
        genres: [],
        summary: null,
      );
      final collection = await collectionRepository.createCollection('À lire');
      await collectionRepository.createCollection('Vide');
      await collectionRepository.setWorkCollections(matchingWork.id, {
        collection.id,
      });
      await pumpLibrary(tester);

      await tester.tap(find.byKey(const ValueKey('library-filter-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(ValueKey('filter-collection-${collection.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('filter-collection-${collection.id}')),
      );
      await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
      await tester.pumpAndSettle();
      expect(find.text('Dans la collection'), findsOneWidget);
      expect(find.text('Hors collection'), findsNothing);
      expect(
        find.byKey(ValueKey('active-collection-${collection.id}')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('library-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-filter-reset')));
      await tester.pumpAndSettle();
      expect(find.text('Dans la collection'), findsOneWidget);
      expect(find.text('Hors collection'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('library-collections-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vide'));
      await tester.pumpAndSettle();
      expect(find.text(Strings.emptyCollection), findsOneWidget);
    },
  );
}
