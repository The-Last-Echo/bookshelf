import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/domain/models/book_lookup_result.dart';
import 'package:bookshelf/domain/models/book_metadata.dart';
import 'package:bookshelf/domain/models/metadata_lookup_error.dart';
import 'package:bookshelf/domain/models/online_access_policy.dart';
import 'package:bookshelf/domain/repositories/settings_repository.dart';
import 'package:bookshelf/domain/services/book_lookup_service.dart';
import 'package:bookshelf/features/add_book/add_book_screen.dart';
import 'package:bookshelf/features/add_book/online_book_search_screen.dart';
import 'package:bookshelf/features/settings/online_sources_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _MemorySettingsRepository implements SettingsRepository {
  _MemorySettingsRepository(Map<String, bool>? initial)
    : values = {
        'online_lookup_enabled': false,
        'source_open_library_enabled': true,
        'source_bnf_enabled': true,
        ...?initial,
      };

  final Map<String, bool> values;

  @override
  Stream<Map<String, bool>> watchSettings() =>
      Stream.value(Map<String, bool>.of(values));

  @override
  Future<void> setBool(String key, bool value) async {
    values[key] = value;
  }
}

class _UnusedSource implements MetadataSource {
  _UnusedSource(this.sourceId);

  @override
  final MetadataSourceId sourceId;

  @override
  Future<List<BookMetadata>> lookupByIsbn(String isbn13) async => [];

  @override
  Future<List<BookMetadata>> search(String text) async => [];
}

class _FakeLookupService extends BookLookupService {
  _FakeLookupService({
    this.searchResult = const BookSearchResult(books: []),
    this.isbnResult = const BookLookupResult(),
  }) : super(
         openLibrary: _UnusedSource(MetadataSourceId.openLibrary),
         bnf: _UnusedSource(MetadataSourceId.bnf),
         policy: const OnlineAccessPolicy(
           onlineLookupEnabled: true,
           sourceSettings: {},
         ),
       );

  BookSearchResult searchResult;
  BookLookupResult isbnResult;
  final searchedTexts = <String>[];
  final lookedUpIsbns = <String>[];

  @override
  Future<BookSearchResult> search(String text) async {
    searchedTexts.add(text);
    return searchResult;
  }

  @override
  Future<BookLookupResult> lookupByIsbn(String isbn) async {
    lookedUpIsbns.add(isbn);
    return isbnResult;
  }
}

class _SearchHarness {
  _SearchHarness({
    required this.container,
    required this.router,
    required this.database,
    required this.settings,
    required this.lookup,
  });

  final ProviderContainer container;
  final GoRouter router;
  final AppDatabase database;
  final _MemorySettingsRepository settings;
  final _FakeLookupService lookup;

  Future<void> dispose() async {
    router.dispose();
    container.dispose();
    await database.close();
  }
}

BookMetadata _book({MetadataSourceId source = MetadataSourceId.openLibrary}) =>
    BookMetadata(
      title: 'The Left Hand of Darkness',
      authors: const ['Ursula K. Le Guin'],
      subjects: const ['Science fiction'],
      publisher: 'Ace Books',
      year: 1969,
      pageCount: 304,
      language: 'en',
      isbn13: '9780441007318',
      isbns: const ['9780441007318'],
      description: 'A novel about Gethen.',
      coverUrl: Uri.parse('https://covers.openlibrary.org/b/id/42-L.jpg'),
      source: source,
      sourceId: 'record-42',
    );

Future<_SearchHarness> _pumpSearch(
  WidgetTester tester, {
  Map<String, bool>? settings,
  _FakeLookupService? lookup,
}) async {
  final database = AppDatabase.forTesting();
  final settingsRepository = _MemorySettingsRepository(settings);
  final service = lookup ?? _FakeLookupService();
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(database),
      settingsRepositoryProvider.overrideWithValue(settingsRepository),
      bookLookupServiceProvider.overrideWithValue(service),
    ],
  );
  final router = GoRouter(
    initialLocation: '/library/add',
    routes: [
      GoRoute(
        path: '/library/add',
        builder: (context, state) => const AddBookScreen(),
        routes: [
          GoRoute(
            path: 'online-search',
            builder: (context, state) => const OnlineBookSearchScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/settings/online-sources',
        builder: (context, state) => const OnlineSourcesScreen(),
      ),
      GoRoute(
        path: '/library',
        builder: (context, state) => const Scaffold(body: Text('Bibliothèque')),
      ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('search-online-book')));
  await tester.pumpAndSettle();
  return _SearchHarness(
    container: container,
    router: router,
    database: database,
    settings: settingsRepository,
    lookup: service,
  );
}

Future<void> _enterAndSearch(WidgetTester tester, String query) async {
  await tester.enterText(
    find.byKey(const ValueKey('online-book-query')),
    query,
  );
  await tester.tap(find.byKey(const ValueKey('online-book-search')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows first-use consent while general lookup is disabled', (
    tester,
  ) async {
    final harness = await _pumpSearch(tester);
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Ursula Le Guin');

    expect(find.text(Strings.onlineConsentTitle), findsOneWidget);
    expect(find.text(Strings.onlineConsentExplanation), findsOneWidget);
    expect(harness.lookup.searchedTexts, isEmpty);
    expect(harness.lookup.lookedUpIsbns, isEmpty);
  });

  testWidgets('refusing consent changes no setting and does not search', (
    tester,
  ) async {
    final harness = await _pumpSearch(tester);
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Ursula Le Guin');
    await tester.tap(find.text(Strings.onlineRefuse));
    await tester.pumpAndSettle();

    expect(find.text(Strings.addBookTitle), findsOneWidget);
    expect(harness.settings.values['online_lookup_enabled'], isFalse);
    expect(harness.settings.values['source_open_library_enabled'], isTrue);
    expect(harness.settings.values['source_bnf_enabled'], isTrue);
    expect(harness.lookup.searchedTexts, isEmpty);
    expect(harness.lookup.lookedUpIsbns, isEmpty);
  });

  testWidgets('authorizing consent enables all settings then searches', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(tester, lookup: lookup);
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Ursula Le Guin');
    await tester.tap(find.text(Strings.onlineAllow));
    await tester.pumpAndSettle();

    expect(harness.settings.values['online_lookup_enabled'], isTrue);
    expect(harness.settings.values['source_open_library_enabled'], isTrue);
    expect(harness.settings.values['source_bnf_enabled'], isTrue);
    expect(lookup.searchedTexts, ['Ursula Le Guin']);
  });

  testWidgets('offers source settings when no source is enabled', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {
        'online_lookup_enabled': true,
        'source_open_library_enabled': false,
        'source_bnf_enabled': false,
      },
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Ursula Le Guin');

    expect(find.text(Strings.onlineNoSourceEnabled), findsOneWidget);
    expect(lookup.searchedTexts, isEmpty);
    await tester.tap(find.text(Strings.onlineConfigureSources));
    await tester.pumpAndSettle();
    expect(find.text(Strings.onlineSourcesTitle), findsOneWidget);
  });

  testWidgets('rejects an empty query without calling the service', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await tester.tap(find.byKey(const ValueKey('online-book-search')));
    await tester.pumpAndSettle();

    expect(find.text(Strings.onlineQueryRequired), findsOneWidget);
    expect(lookup.searchedTexts, isEmpty);
    expect(lookup.lookedUpIsbns, isEmpty);
  });

  testWidgets('rejects an invalid ISBN without calling the service', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, '978-0306406158');

    expect(find.text(Strings.onlineInvalidIsbn), findsOneWidget);
    expect(lookup.searchedTexts, isEmpty);
    expect(lookup.lookedUpIsbns, isEmpty);
  });

  testWidgets('valid hyphenated ISBN calls ISBN lookup in normalized form', (
    tester,
  ) async {
    final lookup = _FakeLookupService(
      isbnResult: BookLookupResult(book: _book()),
    );
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, '0-306-40615-2');

    expect(lookup.lookedUpIsbns, ['9780306406157']);
    expect(lookup.searchedTexts, isEmpty);
  });

  testWidgets('text input calls text search only after submission', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await tester.enterText(
      find.byKey(const ValueKey('online-book-query')),
      'Le Guin',
    );
    await tester.pump();
    expect(lookup.searchedTexts, isEmpty);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(lookup.searchedTexts, ['Le Guin']);
  });

  testWidgets('shows result fields and the source name', (tester) async {
    final lookup = _FakeLookupService(
      searchResult: BookSearchResult(books: [_book()]),
    );
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Le Guin');

    expect(find.text('The Left Hand of Darkness'), findsOneWidget);
    expect(find.textContaining('Ursula K. Le Guin'), findsOneWidget);
    expect(find.textContaining('Ace Books'), findsOneWidget);
    expect(find.textContaining('1969'), findsOneWidget);
    expect(find.textContaining('9780441007318'), findsOneWidget);
    expect(find.textContaining(Strings.openLibrary), findsOneWidget);
  });

  testWidgets('shows results with a message for a partial source failure', (
    tester,
  ) async {
    final lookup = _FakeLookupService(
      searchResult: BookSearchResult(
        books: [_book()],
        failures: {
          MetadataSourceId.bnf: const MetadataNetworkUnavailable(
            'SocketException: host unreachable',
          ),
        },
      ),
    );
    final harness = await _pumpSearch(
      tester,
      lookup: lookup,
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Le Guin');

    expect(find.text('The Left Hand of Darkness'), findsOneWidget);
    expect(
      find.text(Strings.onlinePartialFailures([Strings.bnf])),
      findsOneWidget,
    );
  });

  for (final (label, error, message) in <(String, MetadataLookupError, String)>[
    (
      'network unavailable',
      const MetadataNetworkUnavailable('cause réseau réelle'),
      Strings.onlineErrorNetwork,
    ),
    (
      'request timed out',
      const MetadataRequestTimedOut('cause délai réelle'),
      Strings.onlineErrorTimeout,
    ),
    (
      'source disabled',
      const OnlineAccessDisabled('source désactivée'),
      Strings.onlineErrorDisabled,
    ),
    (
      'other typed error',
      const MetadataServerFailure('réponse réelle du serveur', 503),
      Strings.onlineErrorOther,
    ),
  ]) {
    testWidgets('shows $label details in French and technically', (
      tester,
    ) async {
      final lookup = _FakeLookupService(
        searchResult: BookSearchResult(
          books: const [],
          failures: {MetadataSourceId.bnf: error},
        ),
      );
      final harness = await _pumpSearch(
        tester,
        lookup: lookup,
        settings: {'online_lookup_enabled': true},
      );
      addTearDown(harness.dispose);

      await _enterAndSearch(tester, 'Le Guin');

      expect(find.textContaining(message), findsOneWidget);
      expect(find.text(Strings.backupTechnicalDetails), findsOneWidget);
      await tester.tap(find.text(Strings.backupTechnicalDetails));
      await tester.pumpAndSettle();
      expect(find.textContaining(error.toString()), findsOneWidget);
    });
  }

  testWidgets('shows a dedicated message when the search has no results', (
    tester,
  ) async {
    final harness = await _pumpSearch(
      tester,
      lookup: _FakeLookupService(),
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'livre absent');

    expect(find.text(Strings.onlineNoResults), findsOneWidget);
  });

  testWidgets('previews metadata with the source attribution', (tester) async {
    final harness = await _pumpSearch(
      tester,
      lookup: _FakeLookupService(
        searchResult: BookSearchResult(
          books: [_book(source: MetadataSourceId.bnf)],
        ),
      ),
      settings: {'online_lookup_enabled': true},
    );
    addTearDown(harness.dispose);

    await _enterAndSearch(tester, 'Le Guin');
    await tester.tap(find.byKey(const ValueKey('online-result-record-42')));
    await tester.pumpAndSettle();

    expect(find.text(Strings.onlineBnfAttribution), findsOneWidget);
    expect(find.text('A novel about Gethen.'), findsOneWidget);
    expect(find.text('Science fiction'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets(
    'using metadata opens a prefilled form and writes only after form validation',
    (tester) async {
      final harness = await _pumpSearch(
        tester,
        lookup: _FakeLookupService(
          searchResult: BookSearchResult(books: [_book()]),
        ),
        settings: {'online_lookup_enabled': true},
      );
      addTearDown(harness.dispose);

      await _enterAndSearch(tester, 'Le Guin');
      await tester.tap(find.byKey(const ValueKey('online-result-record-42')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('use-book-metadata')),
        300,
        scrollable: find.descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('use-book-metadata')));
      await tester.pumpAndSettle();

      expect(find.text(Strings.addBookTitle), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('book-title')))
            .controller!
            .text,
        'The Left Hand of Darkness',
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('book-isbn')))
            .controller!
            .text,
        '9780441007318',
      );
      expect(find.text('Ursula K. Le Guin'), findsOneWidget);
      expect(
        await harness.database.select(harness.database.works).get(),
        isEmpty,
      );

      await tester.ensureVisible(find.byKey(const ValueKey('book-save')));
      await tester.tap(find.byKey(const ValueKey('book-save')));
      await tester.pumpAndSettle();

      final savedWorks = await harness.database
          .select(harness.database.works)
          .get();
      expect(savedWorks, hasLength(1));
      expect(savedWorks.single.title, 'The Left Hand of Darkness');
      final savedEditions = await harness.database
          .select(harness.database.editions)
          .get();
      expect(savedEditions.single.coverPath, isNull);
    },
  );
}
