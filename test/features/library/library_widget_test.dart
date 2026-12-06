import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository workRepository;

  setUp(() {
    database = AppDatabase.forTesting();
    workRepository = DriftWorkRepository(database);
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

  void libraryWidgetTest(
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

  libraryWidgetTest('library row displays status and half-star rating', (
    tester,
  ) async {
    final work = await workRepository.createWork(
      title: 'Livre noté',
      authors: ['Une autrice'],
      genres: [],
      summary: '',
    );
    await DriftReadingRepository(database)
        .markAsRead(work.id, ratingHalfStars: 9);
    await pumpLibrary(tester);

    expect(find.text(Strings.libraryStatusRead), findsOneWidget);
    expect(find.text('Une autrice'), findsOneWidget);
    expect(find.byIcon(Icons.star_half), findsOneWidget);
  });

  libraryWidgetTest('library search matches words without accents', (
    tester,
  ) async {
    await workRepository.createWork(
      title: 'Œuvre classique',
      authors: ['Éliade'],
      genres: [],
      summary: '',
    );
    await workRepository.createWork(
      title: 'Livre sans rapport',
      authors: [],
      genres: [],
      summary: '',
    );
    await pumpLibrary(tester);

    final search = find.byKey(const ValueKey('library-search'));
    await tester.enterText(search, 'eliade');
    await tester.pumpAndSettle();
    expect(find.text('Œuvre classique'), findsOneWidget);
    expect(find.text('Livre sans rapport'), findsNothing);

    await tester.enterText(search, 'oeuvre');
    await tester.pumpAndSettle();
    expect(find.text('Œuvre classique'), findsOneWidget);
    expect(find.text('Livre sans rapport'), findsNothing);
  });

  libraryWidgetTest('status filter keeps only selected library rows', (
    tester,
  ) async {
    final unread = await workRepository.createWork(
      title: 'Livre non lu',
      authors: [],
      genres: [],
      summary: '',
    );
    final read = await workRepository.createWork(
      title: 'Livre lu',
      authors: [],
      genres: [],
      summary: '',
    );
    await DriftReadingRepository(database).markAsRead(read.id);
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-status-lu')));
    await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text(read.title), findsOneWidget);
    expect(find.text(unread.title), findsNothing);
    expect(find.byKey(const ValueKey('active-status-lu')), findsOneWidget);
  });

  libraryWidgetTest(
    'minimum rating filter excludes unrated and lower-rated rows',
    (tester) async {
      final high = await workRepository.createWork(
        title: 'Note haute',
        authors: [],
        genres: [],
        summary: '',
      );
      final low = await workRepository.createWork(
        title: 'Note basse',
        authors: [],
        genres: [],
        summary: '',
      );
      final unrated = await workRepository.createWork(
        title: 'Sans note',
        authors: [],
        genres: [],
        summary: '',
      );
      final readings = DriftReadingRepository(database);
      await readings.markAsRead(high.id, ratingHalfStars: 9);
      await readings.markAsRead(low.id, ratingHalfStars: 3);
      await pumpLibrary(tester);

      await tester.tap(find.byKey(const ValueKey('library-filter-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-rating-5')));
      await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
      await tester.pumpAndSettle();

      expect(find.text(high.title), findsOneWidget);
      expect(find.text(low.title), findsNothing);
      expect(find.text(unrated.title), findsNothing);
    },
  );

  libraryWidgetTest('genre filter keeps works with the selected genre', (
    tester,
  ) async {
    final roman = await workRepository.createWork(
      title: 'Roman français',
      authors: [],
      genres: ['Roman'],
      summary: '',
    );
    final policier = await workRepository.createWork(
      title: 'Enquête',
      authors: [],
      genres: ['Policier'],
      summary: '',
    );
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey('filter-genre-${roman.genres.single.id}')),
    );
    await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
    await tester.pumpAndSettle();

    expect(find.text(roman.title), findsOneWidget);
    expect(find.text(policier.title), findsNothing);
  });

  libraryWidgetTest('sort menu orders recent additions first', (tester) async {
    var creationDate = DateTime.utc(2026, 1, 1);
    final clockedRepository = DriftWorkRepository(
      database,
      clock: () {
        final current = creationDate;
        creationDate = creationDate.add(const Duration(seconds: 1));
        return current;
      },
    );
    await clockedRepository.createWork(
      title: 'Alpha',
      authors: [],
      genres: [],
      summary: '',
    );
    await clockedRepository.createWork(
      title: 'Zulu',
      authors: [],
      genres: [],
      summary: '',
    );
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('library-sort-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.sortRecentlyAdded));
    await tester.pumpAndSettle();

    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => (tile.title! as Text).data)
        .toList();
    expect(titles, ['Zulu', 'Alpha']);
  });

  libraryWidgetTest('filter sheet reset restores the unfiltered library', (
    tester,
  ) async {
    final read = await workRepository.createWork(
      title: 'Livre terminé',
      authors: [],
      genres: [],
      summary: '',
    );
    await workRepository.createWork(
      title: 'Livre non lu',
      authors: [],
      genres: [],
      summary: '',
    );
    await DriftReadingRepository(database).markAsRead(read.id);
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-status-lu')));
    await tester.tap(find.byKey(const ValueKey('library-filter-apply')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('active-status-lu')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('library-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-filter-reset')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('active-status-lu')), findsNothing);
    expect(find.text('Livre terminé'), findsOneWidget);
    expect(find.text('Livre non lu'), findsOneWidget);
  });

  libraryWidgetTest(
    'no results can reset the search and show the library again',
    (tester) async {
      await workRepository.createWork(
        title: 'Présent',
        authors: [],
        genres: [],
        summary: '',
      );
      await pumpLibrary(tester);

      await tester.enterText(
        find.byKey(const ValueKey('library-search')),
        'introuvable',
      );
      await tester.pumpAndSettle();

      expect(find.text(Strings.noLibraryResults), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('library-reset-button')));
      await tester.pumpAndSettle();
      expect(find.text('Présent'), findsOneWidget);
      expect(find.text(Strings.noLibraryResults), findsNothing);
    },
  );

  libraryWidgetTest('in-progress row displays its known progress percentage', (
    tester,
  ) async {
    final work = await workRepository.createWork(
      title: 'Lecture en cours',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(pageCount: 100),
    );
    final readings = DriftReadingRepository(
      database,
      clock: () => DateTime.utc(2026, 6, 20, 12),
    );
    final reading = await readings.startReading(work.id, DateTime(2026, 6, 1));
    await readings.recordProgress(reading.id, 25);
    await pumpLibrary(tester);

    expect(find.text(Strings.libraryStatusInProgress), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byKey(ValueKey('library-progress-${work.id}')),
    );
    expect(progress.value, 0.25);
  });
}
