import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bookshelf/data/online/bnf_source.dart';
import 'package:bookshelf/data/online/host_rate_limiter.dart';
import 'package:bookshelf/data/online/http_fetcher.dart';
import 'package:bookshelf/data/online/open_library_source.dart';
import 'package:bookshelf/core/app_info.dart';
import 'package:bookshelf/domain/isbn.dart';
import 'package:bookshelf/domain/models/book_metadata.dart';
import 'package:bookshelf/domain/models/metadata_lookup_error.dart';
import 'package:bookshelf/domain/models/online_access_policy.dart';
import 'package:bookshelf/domain/services/book_lookup_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FixtureFetcher implements HttpFetcher {
  FixtureFetcher(this.response);
  final HttpFetchResponse response;
  int calls = 0;
  Uri? lastUri;

  @override
  Future<HttpFetchResponse> get(
    Uri uri, {
    required Set<String> allowedHosts,
  }) async {
    calls++;
    lastUri = uri;
    return response;
  }
}

OnlineAccessPolicy enabledPolicy({
  bool general = true,
  bool ol = true,
  bool bnf = true,
}) => OnlineAccessPolicy(
  onlineLookupEnabled: general,
  sourceSettings: {
    'source_open_library_enabled': ol,
    'source_bnf_enabled': bnf,
  },
);

Future<HttpFetchResponse> fixture(String name, {int status = 200}) async {
  final bytes = await File('test/fixtures/online/$name').readAsBytes();
  return HttpFetchResponse(status, const {}, bytes);
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  String? value(String name) => values[name.toLowerCase()];

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  void removeAll(String name) => values.remove(name.toLowerCase());

  @override
  void forEach(void Function(String, List<String>) action) {
    values.forEach((name, value) => action(name, [value]));
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.response);
  final HttpClientResponse response;
  final List<_FakeHttpRequest> requests = [];

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final request = _FakeHttpRequest(response);
    requests.add(request);
    return request;
  }

  @override
  void close({bool force = false}) {}

  @override
  String? userAgent;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpRequest implements HttpClientRequest {
  _FakeHttpRequest(this.response);
  final HttpClientResponse response;
  final _FakeHeaders requestHeaders = _FakeHeaders();

  @override
  HttpHeaders get headers => requestHeaders;

  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpResponse({
    required this.statusCode,
    required this.responseHeaders,
    required this.contentLength,
    required this._body,
  });

  final Stream<List<int>> _body;
  final _FakeHeaders responseHeaders;

  @override
  final int statusCode;
  @override
  final int contentLength;
  @override
  HttpHeaders get headers => responseHeaders;
  @override
  bool get isRedirect => statusCode >= 300 && statusCode < 400;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _body.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Future<E> drain<E>([E? futureValue]) async {
    await _body.drain<void>();
    return futureValue as E;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('analyse des fixtures Open Library', () {
    test('analyse la réponse réelle par ISBN', () async {
      final fetcher = FixtureFetcher(await fixture('openlibrary-isbn.json'));
      final source = OpenLibrarySource(
        fetcher,
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      final books = await source.lookupByIsbn('9780747532699');
      expect(books, isNotEmpty);
      expect(books.first.title, isNotEmpty);
      expect(fetcher.calls, 1);
    });

    test('analyse la réponse réelle de recherche texte', () async {
      final fetcher = FixtureFetcher(await fixture('openlibrary-search.json'));
      final source = OpenLibrarySource(
        fetcher,
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      expect(await source.search('Harry Potter'), isNotEmpty);
    });

    test(
      'analyse la réponse réelle introuvable et la fixture incomplète',
      () async {
        final empty = OpenLibrarySource(
          FixtureFetcher(await fixture('openlibrary-not-found.json')),
          HostRateLimiter(delay: (_) async {}),
          enabledPolicy(),
        );
        expect(await empty.lookupByIsbn('9780000000002'), isEmpty);
        final incomplete = OpenLibrarySource(
          FixtureFetcher(await fixture('openlibrary-incomplete.json')),
          HostRateLimiter(delay: (_) async {}),
          enabledPolicy(),
        );
        final books = await incomplete.search('Notice minimale');
        expect(books.single.title, 'The three voices of poetry');
        expect(books.single.pageCount, isNull);
      },
    );
  });

  group('analyse des fixtures BnF', () {
    test('analyse la réponse réelle de recherche texte', () async {
      final fetcher = FixtureFetcher(await fixture('bnf-search.xml'));
      final source = BnfSource(
        fetcher,
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      final books = await source.search('Harry Potter');
      expect(books, isNotEmpty);
      expect(books.first.title, isNotEmpty);
    });

    test('analyse les réponses ISBN réelles et la notice incomplète', () async {
      for (final name in [
        'bnf-isbn.xml',
        'bnf-not-found.xml',
        'bnf-incomplete.xml',
      ]) {
        final source = BnfSource(
          FixtureFetcher(await fixture(name)),
          HostRateLimiter(delay: (_) async {}),
          enabledPolicy(),
        );
        final books = await source.search('test');
        expect(books, name == 'bnf-incomplete.xml' ? hasLength(1) : isEmpty);
      }
    });
  });

  group('politique d’accès réseau', () {
    for (final sourceName in ['Open Library', 'BnF']) {
      for (final scenario in [
        ('général désactivé', false, true),
        ('source désactivée', true, false),
        ('les deux désactivés', false, false),
      ]) {
        test('$sourceName : aucun appel HTTP si ${scenario.$1}', () async {
          final fetcher = FixtureFetcher(const HttpFetchResponse(200, {}, []));
          final policy = enabledPolicy(
            general: scenario.$2,
            ol: sourceName == 'Open Library' ? scenario.$3 : true,
            bnf: sourceName == 'BnF' ? scenario.$3 : true,
          );
          final MetadataSource source = sourceName == 'Open Library'
              ? OpenLibrarySource(
                  fetcher,
                  HostRateLimiter(delay: (_) async {}),
                  policy,
                )
              : BnfSource(
                  fetcher,
                  HostRateLimiter(delay: (_) async {}),
                  policy,
                );
          await expectLater(
            source.lookupByIsbn('9780747532699'),
            throwsA(isA<OnlineAccessDisabled>()),
          );
          expect(fetcher.calls, 0);
        });
      }
    }

    test('un ISBN-10 est converti avant la requête', () async {
      final fetcher = FixtureFetcher(await fixture('openlibrary-isbn.json'));
      final source = OpenLibrarySource(
        fetcher,
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      expect(normalizeIsbn('0747532699'), '9780747532699');
      await source.lookupByIsbn('0747532699');
      expect(fetcher.lastUri!.queryParameters['isbn'], '9780747532699');
    });
  });

  group('service, repli et fusion', () {
    test(
      'les valeurs principales gagnent et les champs vides sont complétés',
      () {
        const first = BookMetadata(
          title: 'Titre préféré',
          authors: ['Auteur A'],
          subjects: [],
          source: MetadataSourceId.bnf,
          sourceId: 'bnf-1',
        );
        const second = BookMetadata(
          title: 'Autre titre',
          authors: ['Auteur B'],
          subjects: ['sujet'],
          publisher: 'Éditeur',
          source: MetadataSourceId.openLibrary,
          sourceId: 'ol-1',
        );
        final merged = first.merge(second);
        expect(merged.title, 'Titre préféré');
        expect(merged.publisher, 'Éditeur');
        expect(
          merged.attributions,
          containsAll([MetadataSourceId.bnf, MetadataSourceId.openLibrary]),
        );
      },
    );

    test(
      'la recherche conserve les résultats de la source qui réussit',
      () async {
        final success = _StubSource(MetadataSourceId.openLibrary, [
          const BookMetadata(
            title: 'Livre',
            authors: [],
            subjects: [],
            isbn13: '9780747532699',
            source: MetadataSourceId.openLibrary,
            sourceId: 'OL1',
          ),
        ]);
        final failure = _StubSource(
          MetadataSourceId.bnf,
          [],
          failure: const MetadataNetworkUnavailable('offline'),
        );
        final result = await BookLookupService(
          openLibrary: success,
          bnf: failure,
          policy: enabledPolicy(),
        ).search('book');
        expect(result.books.single.title, 'Livre');
        expect(
          result.failures[MetadataSourceId.bnf],
          isA<MetadataNetworkUnavailable>(),
        );
      },
    );

    test('le cache en mémoire évite le second appel', () async {
      final source = _StubSource(MetadataSourceId.openLibrary, []);
      final service = BookLookupService(
        openLibrary: source,
        bnf: _StubSource(MetadataSourceId.bnf, []),
        policy: enabledPolicy(),
      );
      await service.search('book');
      await service.search('book');
      expect(source.calls, 1);
    });

    test('un ISBN français essaie Open Library après BnF désactivée', () async {
      final primary = _StubSource(MetadataSourceId.bnf, []);
      final fallback = _StubSource(MetadataSourceId.openLibrary, [
        const BookMetadata(
          title: 'Livre repli',
          authors: [],
          subjects: [],
          isbn13: '9782070360024',
          source: MetadataSourceId.openLibrary,
          sourceId: 'OL2',
        ),
      ]);
      final result = await BookLookupService(
        openLibrary: fallback,
        bnf: primary,
        policy: enabledPolicy(bnf: false),
      ).lookupByIsbn('9782070360024');
      expect(result.book?.title, 'Livre repli');
      expect(primary.calls, 0);
      expect(fallback.calls, 1);
      expect(
        result.failures[MetadataSourceId.bnf],
        isA<OnlineAccessDisabled>(),
      );
    });

    test(
      'la recherche fusionne les doublons ISBN et plafonne à vingt',
      () async {
        final first = _StubSource(MetadataSourceId.openLibrary, [
          const BookMetadata(
            title: 'Titre prioritaire',
            authors: [],
            subjects: [],
            isbn13: '9780747532699',
            source: MetadataSourceId.openLibrary,
            sourceId: 'OL3',
          ),
          ...List.generate(
            25,
            (index) => BookMetadata(
              title: 'Livre $index',
              authors: const [],
              subjects: const [],
              isbn13: '97800000000${index.toString().padLeft(2, '0')}',
              source: MetadataSourceId.openLibrary,
              sourceId: 'OL$index',
            ),
          ),
        ]);
        final second = _StubSource(MetadataSourceId.bnf, [
          const BookMetadata(
            title: 'Titre secondaire',
            authors: [],
            subjects: [],
            publisher: 'Éditeur BnF',
            isbn13: '9780747532699',
            source: MetadataSourceId.bnf,
            sourceId: 'FR1',
          ),
        ]);
        final result = await BookLookupService(
          openLibrary: first,
          bnf: second,
          policy: enabledPolicy(),
        ).search('Harry Potter');
        expect(result.books, hasLength(20));
        final merged = result.books.firstWhere(
          (book) => book.isbn13 == '9780747532699',
        );
        expect(merged.title, 'Titre prioritaire');
        expect(merged.publisher, 'Éditeur BnF');
      },
    );
  });

  group('classification des réponses réseau', () {
    test('HTTP 429 devient MetadataRateLimited', () async {
      final source = OpenLibrarySource(
        FixtureFetcher(const HttpFetchResponse(429, {}, [])),
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      await expectLater(
        source.search('x'),
        throwsA(isA<MetadataRateLimited>()),
      );
    });
    test('HTTP 503 devient MetadataServerFailure', () async {
      final source = OpenLibrarySource(
        FixtureFetcher(const HttpFetchResponse(503, {}, [])),
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      await expectLater(
        source.search('x'),
        throwsA(isA<MetadataServerFailure>()),
      );
    });
    test('JSON illisible devient MetadataUnreadableResponse', () async {
      final source = OpenLibrarySource(
        FixtureFetcher(const HttpFetchResponse(200, {}, [123])),
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      await expectLater(
        source.search('x'),
        throwsA(isA<MetadataUnreadableResponse>()),
      );
    });
    test('contenu JSON inattendu devient MetadataUnexpectedContent', () async {
      final source = OpenLibrarySource(
        FixtureFetcher(HttpFetchResponse(200, {}, utf8.encode('{}'))),
        HostRateLimiter(delay: (_) async {}),
        enabledPolicy(),
      );
      await expectLater(
        source.search('x'),
        throwsA(isA<MetadataUnexpectedContent>()),
      );
    });

    test('dépassement de taille devient MetadataResponseTooLarge', () async {
      final client = _FakeHttpClient(
        _FakeHttpResponse(
          statusCode: 200,
          responseHeaders: _FakeHeaders(),
          contentLength: 3,
          body: Stream.value([1, 2, 3]),
        ),
      );
      final fetcher = IoHttpFetcher(
        userAgent: bookshelfUserAgent(appVersion),
        maxBytes: 2,
        client: client,
      );
      await expectLater(
        fetcher.get(
          Uri.https('openlibrary.org', '/'),
          allowedHosts: {'openlibrary.org'},
        ),
        throwsA(isA<MetadataResponseTooLarge>()),
      );
    });

    test('un délai dépassé devient MetadataRequestTimedOut', () async {
      final client = _FakeHttpClient(
        _FakeHttpResponse(
          statusCode: 200,
          responseHeaders: _FakeHeaders(),
          contentLength: -1,
          body: Stream<List<int>>.fromFuture(
            Future.delayed(const Duration(milliseconds: 50), () => [1]),
          ),
        ),
      );
      final fetcher = IoHttpFetcher(
        userAgent: bookshelfUserAgent(appVersion),
        timeout: const Duration(milliseconds: 5),
        client: client,
      );
      await expectLater(
        fetcher.get(
          Uri.https('openlibrary.org', '/'),
          allowedHosts: {'openlibrary.org'},
        ),
        throwsA(isA<MetadataRequestTimedOut>()),
      );
    });

    test('une redirection vers un hôte inconnu est refusée', () async {
      final headers = _FakeHeaders()
        ..values['location'] = 'https://unknown.example/next';
      final client = _FakeHttpClient(
        _FakeHttpResponse(
          statusCode: 302,
          responseHeaders: headers,
          contentLength: 0,
          body: const Stream.empty(),
        ),
      );
      final fetcher = IoHttpFetcher(
        userAgent: bookshelfUserAgent(appVersion),
        client: client,
      );
      await expectLater(
        fetcher.get(
          Uri.https('openlibrary.org', '/'),
          allowedHosts: {'openlibrary.org'},
        ),
        throwsA(isA<MetadataUnexpectedContent>()),
      );
      expect(client.requests, hasLength(1));
    });

    test('HttpClient transmet le User-Agent exact', () async {
      final client = _FakeHttpClient(
        _FakeHttpResponse(
          statusCode: 200,
          responseHeaders: _FakeHeaders(),
          contentLength: 0,
          body: const Stream.empty(),
        ),
      );
      final fetcher = IoHttpFetcher(
        userAgent: bookshelfUserAgent(appVersion),
        client: client,
      );
      await fetcher.get(
        Uri.https('openlibrary.org', '/'),
        allowedHosts: {'openlibrary.org'},
      );
      expect(
        client.requests.single.requestHeaders.value(
          HttpHeaders.userAgentHeader,
        ),
        'Bookshelf/0.1.0+1 (+https://github.com/the-last-echo/bookshelf)',
      );
    });
  });

  test('le limiteur injecte le délai minimum par hôte', () async {
    final delays = <Duration>[];
    var now = DateTime.utc(2026);
    final limiter = HostRateLimiter(
      clock: () => now,
      delay: (duration) async {
        delays.add(duration);
        now = now.add(duration);
      },
    );
    await limiter.waitFor('example.org');
    await limiter.waitFor('example.org');
    expect(delays, [const Duration(milliseconds: 1100)]);
  });

  test('le User-Agent suit le contrat applicatif', () {
    expect(
      bookshelfUserAgent(appVersion),
      'Bookshelf/0.1.0+1 (+https://github.com/the-last-echo/bookshelf)',
    );
  });

  test('les erreurs disposent de types distincts', () {
    final errors = <MetadataLookupError>[
      const OnlineAccessDisabled('off'),
      const MetadataNetworkUnavailable('off'),
      const MetadataRequestTimedOut('timeout'),
      const MetadataRateLimited('429'),
      const MetadataServerFailure('server', 503),
      const MetadataUnreadableResponse('bad'),
      const MetadataResponseTooLarge('large'),
      const MetadataUnexpectedContent('unexpected'),
    ];
    expect(errors.map((error) => error.runtimeType).toSet(), hasLength(8));
  });
}

class _StubSource implements MetadataSource {
  _StubSource(this.sourceId, this.results, {this.failure});
  @override
  final MetadataSourceId sourceId;
  final List<BookMetadata> results;
  final MetadataLookupError? failure;
  int calls = 0;

  @override
  Future<List<BookMetadata>> lookupByIsbn(String isbn13) async => _run();
  @override
  Future<List<BookMetadata>> search(String text) async => _run();
  List<BookMetadata> _run() {
    calls++;
    if (failure != null) throw failure!;
    return results;
  }
}
