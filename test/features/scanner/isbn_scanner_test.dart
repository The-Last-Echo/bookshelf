import 'dart:async';

import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/book_lookup_result.dart';
import 'package:bookshelf/domain/models/book_metadata.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/metadata_lookup_error.dart';
import 'package:bookshelf/domain/models/online_access_policy.dart';
import 'package:bookshelf/domain/repositories/settings_repository.dart';
import 'package:bookshelf/domain/services/book_lookup_service.dart';
import 'package:bookshelf/features/add_book/add_book_screen.dart';
import 'package:bookshelf/features/add_book/online_book_search_screen.dart';
import 'package:bookshelf/features/scanner/isbn_scanner.dart';
import 'package:bookshelf/features/scanner/isbn_scanner_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeScannerDriver implements IsbnScannerDriver {
  final codeController = StreamController<IsbnScannerCode>.broadcast();
  final stateNotifier = ValueNotifier(const IsbnScannerViewState.ready());
  int toggleCalls = 0;
  int retryCalls = 0;
  int settingsCalls = 0;
  int disposeCalls = 0;

  void emitCode(String text, {bool isEan13 = true}) {
    codeController.add(IsbnScannerCode(text: text, isEan13: isEan13));
  }

  @override
  Stream<IsbnScannerCode> get codes => codeController.stream;

  @override
  ValueListenable<IsbnScannerViewState> get state => stateNotifier;

  @override
  Widget buildCameraPreview(BuildContext context) => const ColoredBox(
    key: ValueKey('fake-camera-preview'),
    color: Colors.black,
  );

  @override
  Future<void> toggleTorch() async {
    toggleCalls++;
    final torch = stateNotifier.value.torch == IsbnScannerTorchState.on
        ? IsbnScannerTorchState.off
        : IsbnScannerTorchState.on;
    stateNotifier.value = IsbnScannerViewState.ready(torch: torch);
  }

  @override
  Future<void> retryCamera() async {
    retryCalls++;
  }

  @override
  Future<void> openSettings() async {
    settingsCalls++;
  }

  void fail(IsbnScannerFailureKind kind, Object cause) {
    stateNotifier.value = IsbnScannerViewState.failed(kind: kind, cause: cause);
  }

  @override
  void dispose() {
    disposeCalls++;
    codeController.close();
    stateNotifier.dispose();
  }
}

class _FakeIsbnScanner implements IsbnScanner {
  _FakeIsbnScanner(this.result);

  final String? result;

  @override
  Future<String?> scan(BuildContext context) async => result;
}

class _MemorySettingsRepository implements SettingsRepository {
  _MemorySettingsRepository({bool onlineEnabled = false})
    : values = {
        'online_lookup_enabled': onlineEnabled,
        'source_open_library_enabled': true,
        'source_bnf_enabled': true,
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
  @override
  MetadataSourceId get sourceId => MetadataSourceId.openLibrary;

  @override
  Future<List<BookMetadata>> lookupByIsbn(String isbn13) async => [];

  @override
  Future<List<BookMetadata>> search(String text) async => [];
}

class _FakeLookupService extends BookLookupService {
  _FakeLookupService({BookLookupResult? isbnResult})
    : isbnResult = isbnResult ?? const BookLookupResult(),
      super(
        openLibrary: _UnusedSource(),
        bnf: _UnusedSource(),
        policy: const OnlineAccessPolicy(
          onlineLookupEnabled: true,
          sourceSettings: {},
        ),
      );

  final BookLookupResult isbnResult;
  final lookedUpIsbns = <String>[];
  final searchedTexts = <String>[];

  @override
  Future<BookLookupResult> lookupByIsbn(String isbn) async {
    lookedUpIsbns.add(isbn);
    return isbnResult;
  }

  @override
  Future<BookSearchResult> search(String text) async {
    searchedTexts.add(text);
    return const BookSearchResult(books: []);
  }
}

class _ScannerHarness {
  _ScannerHarness(_FakeScannerDriver driver) : _createDriver = (() => driver);

  _ScannerHarness.withFactory(this._createDriver);

  final _FakeScannerDriver Function() _createDriver;
  final drivers = <_FakeScannerDriver>[];
  String? result;
  bool returned = false;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isbnScannerDriverProvider.overrideWith((ref) {
            final driver = _createDriver();
            drivers.add(driver);
            ref.onDispose(driver.dispose);
            return driver;
          }),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const ValueKey('open-scanner'),
                onPressed: () async {
                  result = await Navigator.of(context).push<String?>(
                    MaterialPageRoute<String?>(
                      builder: (_) => const IsbnScannerScreen(),
                    ),
                  );
                  returned = true;
                },
                child: const Text('Open scanner'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-scanner')));
    await tester.pumpAndSettle();
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }
}

class _SearchHarness {
  _SearchHarness({
    required this.container,
    required this.router,
    required this.database,
    required this.lookup,
  });

  final ProviderContainer container;
  final GoRouter router;
  final AppDatabase database;
  final _FakeLookupService lookup;

  Future<void> open(WidgetTester tester) async {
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
  }

  Future<void> dispose() async {
    router.dispose();
    container.dispose();
    await database.close();
  }
}

BookMetadata _book() => BookMetadata(
  title: 'The Left Hand of Darkness',
  authors: const ['Ursula K. Le Guin'],
  subjects: const ['Science fiction'],
  publisher: 'Ace Books',
  year: 1969,
  pageCount: 304,
  language: 'en',
  isbn13: '9780306406157',
  isbns: const ['9780306406157'],
  description: 'A novel about Gethen.',
  coverUrl: Uri.parse('https://covers.openlibrary.org/b/id/42-L.jpg'),
  source: MetadataSourceId.openLibrary,
  sourceId: 'record-42',
);

Future<_SearchHarness> _pumpSearch(
  WidgetTester tester, {
  required Map<String, bool> settings,
  required _FakeLookupService lookup,
  required _FakeIsbnScanner scanner,
}) async {
  final database = AppDatabase.forTesting();
  final repository = _MemorySettingsRepository(
    onlineEnabled: settings['online_lookup_enabled'] ?? false,
  );
  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(database),
      settingsRepositoryProvider.overrideWithValue(repository),
      bookLookupServiceProvider.overrideWithValue(lookup),
      isbnScannerProvider.overrideWithValue(scanner),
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
        builder: (context, state) => const Scaffold(),
      ),
      GoRoute(path: '/library', builder: (context, state) => const Scaffold()),
    ],
  );
  final harness = _SearchHarness(
    container: container,
    router: router,
    database: database,
    lookup: lookup,
  );
  await harness.open(tester);
  return harness;
}

void main() {
  testWidgets('non-book EAN-13 shows a floating snackbar and keeps scanning', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);

    driver.emitCode('4006381333931');
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      find.byKey(const ValueKey('isbn-scanner-invalid-code')),
      findsOneWidget,
    );
    expect(find.byType(IsbnScannerScreen), findsOneWidget);
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.duration, const Duration(seconds: 2));
    expect(snackBar.behavior, SnackBarBehavior.floating);
    expect(snackBar.margin, const EdgeInsets.fromLTRB(16, 0, 16, 88));

    await harness.dispose(tester);
  });

  testWidgets('QR code text shows a snackbar and keeps scanning', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);

    driver.emitCode('https://example.org', isEan13: false);
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text(Strings.scannerInvalidCode), findsOneWidget);
    expect(find.byType(IsbnScannerScreen), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('valid ISBN text read from a QR code is rejected', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);

    driver.emitCode('9780306406157', isEan13: false);
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text(Strings.scannerInvalidCode), findsOneWidget);
    expect(find.byType(IsbnScannerScreen), findsOneWidget);
    expect(harness.returned, isFalse);
    await harness.dispose(tester);
  });

  testWidgets(
    'same invalid code is suppressed until its three-second cooldown expires',
    (tester) async {
      final haptics = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final driver = _FakeScannerDriver();
      final harness = _ScannerHarness(driver);
      await harness.open(tester);

      driver.emitCode('4006381333931');
      await tester.pump(const Duration(milliseconds: 16));
      expect(haptics, hasLength(1));
      expect(haptics.single.arguments, 'HapticFeedbackType.lightImpact');
      final firstSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));

      await tester.pump(const Duration(seconds: 1));
      driver.emitCode('4006381333931');
      await tester.pump(const Duration(milliseconds: 16));
      expect(haptics, hasLength(1));
      expect(
        identical(
          tester.widget<SnackBar>(find.byType(SnackBar)),
          firstSnackBar,
        ),
        isTrue,
      );

      await tester.pump(const Duration(seconds: 2));
      driver.emitCode('4006381333931');
      await tester.pump(const Duration(milliseconds: 16));
      expect(haptics, hasLength(2));
      expect(haptics.last.arguments, 'HapticFeedbackType.lightImpact');
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        identical(
          tester.widget<SnackBar>(find.byType(SnackBar)),
          firstSnackBar,
        ),
        isFalse,
      );
      expect(find.byType(IsbnScannerScreen), findsOneWidget);
      await harness.dispose(tester);
    },
  );

  testWidgets('different invalid code replaces the current snackbar', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);

    driver.emitCode('4006381333931');
    await tester.pump(const Duration(milliseconds: 16));
    final firstSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));

    driver.emitCode('https://example.org', isEan13: false);
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      identical(tester.widget<SnackBar>(find.byType(SnackBar)), firstSnackBar),
      isFalse,
    );
    expect(find.byType(IsbnScannerScreen), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('valid code closes the scanner and returns its ISBN', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);

    driver.emitCode('9791234567896');
    await tester.pumpAndSettle();

    expect(harness.returned, isTrue);
    expect(harness.result, '9791234567896');
    expect(find.byType(SnackBar), findsNothing);
    await harness.dispose(tester);
  });

  testWidgets(
    'closing the scanner disposes its driver once and reopening creates another',
    (tester) async {
      final harness = _ScannerHarness.withFactory(_FakeScannerDriver.new);
      await harness.open(tester);
      final firstDriver = harness.drivers.single;

      await tester.tap(find.byKey(const ValueKey('isbn-scanner-close')));
      await tester.pumpAndSettle();
      expect(firstDriver.disposeCalls, 1);

      await tester.tap(find.byKey(const ValueKey('open-scanner')));
      await tester.pumpAndSettle();
      expect(harness.drivers, hasLength(2));
      expect(identical(harness.drivers.first, harness.drivers.last), isFalse);

      await harness.dispose(tester);
      expect(firstDriver.disposeCalls, 1);
      expect(harness.drivers.last.disposeCalls, 1);
    },
  );

  testWidgets('manual button and close icon return no ISBN', (tester) async {
    for (final key in const [
      ValueKey('isbn-scanner-manual'),
      ValueKey('isbn-scanner-close'),
    ]) {
      final driver = _FakeScannerDriver();
      final harness = _ScannerHarness(driver);
      await harness.open(tester);
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();

      expect(harness.returned, isTrue);
      expect(harness.result, isNull);
      await harness.dispose(tester);
    }
  });

  testWidgets('torch is hidden when unavailable and toggles with labels', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);
    expect(find.byKey(const ValueKey('isbn-scanner-torch')), findsNothing);

    driver.stateNotifier.value = const IsbnScannerViewState.ready(
      torch: IsbnScannerTorchState.off,
    );
    await tester.pump();
    expect(find.byTooltip(Strings.scannerTorchOn), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('isbn-scanner-torch')));
    await tester.pump();
    expect(driver.toggleCalls, 1);
    expect(find.byTooltip(Strings.scannerTorchOff), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('isbn-scanner-torch')));
    await tester.pump();
    expect(driver.toggleCalls, 2);
    expect(find.byTooltip(Strings.scannerTorchOn), findsOneWidget);
    await harness.dispose(tester);
  });

  testWidgets('camera permission error offers retry and settings actions', (
    tester,
  ) async {
    final driver = _FakeScannerDriver();
    final harness = _ScannerHarness(driver);
    await harness.open(tester);
    driver.fail(
      IsbnScannerFailureKind.cameraPermissionDenied,
      StateError('permission denied'),
    );
    await tester.pump();

    expect(find.text(Strings.scannerCameraDenied), findsOneWidget);
    expect(find.text(Strings.scannerCameraSettings), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('isbn-scanner-retry')));
    await tester.pump();
    expect(driver.retryCalls, 1);
    await tester.tap(find.byKey(const ValueKey('isbn-scanner-open-settings')));
    await tester.pump();
    expect(driver.settingsCalls, 1);

    await tester.tap(find.byKey(const ValueKey('isbn-scanner-manual')));
    await tester.pumpAndSettle();
    expect(harness.returned, isTrue);
    expect(harness.result, isNull);
    await harness.dispose(tester);
  });

  testWidgets(
    'missing camera explains unavailability without permission steps',
    (tester) async {
      final driver = _FakeScannerDriver();
      final harness = _ScannerHarness(driver);
      await harness.open(tester);
      driver.fail(
        IsbnScannerFailureKind.cameraUnavailable,
        StateError('no camera'),
      );
      await tester.pump();

      expect(find.text(Strings.scannerCameraUnavailable), findsOneWidget);
      expect(find.byKey(const ValueKey('isbn-scanner-retry')), findsNothing);
      expect(
        find.byKey(const ValueKey('isbn-scanner-open-settings')),
        findsNothing,
      );
      await harness.dispose(tester);
    },
  );

  testWidgets(
    'unexpected camera error exposes its cause in technical details',
    (tester) async {
      final driver = _FakeScannerDriver();
      final harness = _ScannerHarness(driver);
      await harness.open(tester);
      driver.fail(
        IsbnScannerFailureKind.unexpected,
        StateError('native camera backend failed'),
      );
      await tester.pump();

      expect(find.text(Strings.scannerUnexpectedError), findsOneWidget);
      await tester.tap(find.text(Strings.scannerTechnicalDetails));
      await tester.pumpAndSettle();
      expect(
        find.text('Bad state: native camera backend failed'),
        findsOneWidget,
      );
      await harness.dispose(tester);
    },
  );

  testWidgets('add form scan fills ISBN', (tester) async {
    final database = AppDatabase.forTesting();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        isbnScannerProvider.overrideWithValue(
          _FakeIsbnScanner('9780306406157'),
        ),
      ],
    );
    final router = GoRouter(
      initialLocation: '/library/add',
      routes: [
        GoRoute(
          path: '/library/add',
          builder: (context, state) => const AddBookScreen(),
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
    await tester.tap(find.byKey(const ValueKey('scan-book-isbn')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('book-isbn')))
          .controller!
          .text,
      '9780306406157',
    );
    router.dispose();
    container.dispose();
    await database.close();
  });

  testWidgets('add form cancellation leaves ISBN unchanged', (tester) async {
    final database = AppDatabase.forTesting();
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        isbnScannerProvider.overrideWithValue(_FakeIsbnScanner(null)),
      ],
    );
    final router = GoRouter(
      initialLocation: '/library/add',
      routes: [
        GoRoute(
          path: '/library/add',
          builder: (context, state) => const AddBookScreen(),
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
    await tester.enterText(
      find.byKey(const ValueKey('book-isbn')),
      '9780306406157',
    );
    await tester.tap(find.byKey(const ValueKey('scan-book-isbn')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(find.byKey(const ValueKey('book-isbn')))
          .controller!
          .text,
      '9780306406157',
    );
    router.dispose();
    container.dispose();
    await database.close();
  });

  testWidgets('scanned duplicate ISBN still prompts before saving', (
    tester,
  ) async {
    final database = AppDatabase.forTesting();
    await DriftWorkRepository(database).createWork(
      title: 'Livre existant',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406157'),
    );
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        isbnScannerProvider.overrideWithValue(
          _FakeIsbnScanner('9780306406157'),
        ),
      ],
    );
    final router = GoRouter(
      initialLocation: '/library/add',
      routes: [
        GoRoute(
          path: '/library/add',
          builder: (context, state) => const AddBookScreen(),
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
    await tester.tap(find.byKey(const ValueKey('scan-book-isbn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('book-title')),
      'Nouvelle édition',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('book-save')));
    await tester.tap(find.byKey(const ValueKey('book-save')));
    await tester.pumpAndSettle();

    expect(find.text(Strings.duplicateIsbnTitle), findsOneWidget);
    expect(
      find.text(Strings.duplicateIsbnConfirmation('9780306406157')),
      findsOneWidget,
    );
    expect(await database.select(database.works).get(), hasLength(1));
    router.dispose();
    container.dispose();
    await database.close();
  });

  testWidgets(
    'online scan with consent performs one ISBN lookup and shows result',
    (tester) async {
      final lookup = _FakeLookupService(
        isbnResult: BookLookupResult(book: _book()),
      );
      final harness = await _pumpSearch(
        tester,
        settings: const {'online_lookup_enabled': true},
        lookup: lookup,
        scanner: _FakeIsbnScanner('9780306406157'),
      );
      await tester.tap(find.byKey(const ValueKey('scan-online-isbn')));
      await tester.pumpAndSettle();

      expect(lookup.lookedUpIsbns, ['9780306406157']);
      expect(lookup.searchedTexts, isEmpty);
      expect(find.text('The Left Hand of Darkness'), findsOneWidget);
      await harness.dispose();
    },
  );

  testWidgets('cancelled online scan does not search', (tester) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      settings: const {'online_lookup_enabled': true},
      lookup: lookup,
      scanner: _FakeIsbnScanner(null),
    );
    await tester.tap(find.byKey(const ValueKey('scan-online-isbn')));
    await tester.pumpAndSettle();

    expect(lookup.lookedUpIsbns, isEmpty);
    expect(lookup.searchedTexts, isEmpty);
    await harness.dispose();
  });

  testWidgets('refusing first-use consent after a scan does not search', (
    tester,
  ) async {
    final lookup = _FakeLookupService();
    final harness = await _pumpSearch(
      tester,
      settings: const {'online_lookup_enabled': false},
      lookup: lookup,
      scanner: _FakeIsbnScanner('9780306406157'),
    );
    await tester.tap(find.byKey(const ValueKey('scan-online-isbn')));
    await tester.pumpAndSettle();

    expect(find.text(Strings.onlineConsentTitle), findsOneWidget);
    expect(lookup.lookedUpIsbns, isEmpty);
    await tester.tap(find.text(Strings.onlineRefuse));
    await tester.pumpAndSettle();

    expect(lookup.lookedUpIsbns, isEmpty);
    expect(lookup.searchedTexts, isEmpty);
    await harness.dispose();
  });
}
