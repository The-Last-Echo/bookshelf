import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/book_lookup_query.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/models/metadata_lookup_error.dart';
import '../../domain/models/book_lookup_result.dart';
import '../scanner/isbn_scanner.dart';

class OnlineBookSearchScreen extends ConsumerStatefulWidget {
  const OnlineBookSearchScreen({super.key});

  @override
  ConsumerState<OnlineBookSearchScreen> createState() =>
      _OnlineBookSearchScreenState();
}

class _OnlineBookSearchScreenState
    extends ConsumerState<OnlineBookSearchScreen> {
  final _queryController = TextEditingController();
  bool _loading = false;
  bool _searched = false;
  bool _noResults = false;
  bool _sourcesUnavailable = false;
  String? _inputMessage;
  List<BookMetadata> _books = [];
  Map<MetadataSourceId, MetadataLookupError> _failures = {};
  Object? _unexpectedError;
  StackTrace? _unexpectedStackTrace;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_loading) return;
    final query = parseBookLookupQuery(_queryController.text);
    setState(() {
      _inputMessage = switch (query.kind) {
        BookLookupInputKind.empty => Strings.onlineQueryRequired,
        BookLookupInputKind.invalidIsbn => Strings.onlineInvalidIsbn,
        _ => null,
      };
      _books = [];
      _failures = {};
      _unexpectedError = null;
      _unexpectedStackTrace = null;
      _searched = false;
      _noResults = false;
      _sourcesUnavailable = false;
    });
    if (query.kind == BookLookupInputKind.empty ||
        query.kind == BookLookupInputKind.invalidIsbn) {
      return;
    }

    setState(() => _loading = true);
    late Map<String, bool> settings;
    try {
      settings = await ref.read(settingsProvider.future);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _loading = false;
          _unexpectedError = error;
          _unexpectedStackTrace = stackTrace;
          _searched = true;
        });
      }
      return;
    }
    if (!mounted) return;
    if (!(settings['online_lookup_enabled'] ?? false)) {
      setState(() => _loading = false);
      final choice = await showDialog<_ConsentChoice>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(Strings.onlineConsentTitle),
          content: SingleChildScrollView(
            child: Text(Strings.onlineConsentExplanation),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _ConsentChoice.refuse),
              child: const Text(Strings.onlineRefuse),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _ConsentChoice.settings),
              child: const Text(Strings.onlineConfigureSources),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _ConsentChoice.allow),
              child: const Text(Strings.onlineAllow),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (choice == _ConsentChoice.refuse || choice == null) {
        context.pop();
        return;
      }
      if (choice == _ConsentChoice.settings) {
        await context.push('/settings/online-sources');
        return;
      }

      setState(() => _loading = true);
      try {
        final repository = ref.read(settingsRepositoryProvider);
        await repository.setBool('online_lookup_enabled', true);
        await repository.setBool('source_open_library_enabled', true);
        await repository.setBool('source_bnf_enabled', true);
        if (!mounted) return;
        ref.invalidate(settingsProvider);
        settings = await ref.read(settingsProvider.future);
      } catch (error, stackTrace) {
        if (mounted) {
          setState(() {
            _loading = false;
            _unexpectedError = error;
            _unexpectedStackTrace = stackTrace;
            _searched = true;
          });
        }
        return;
      }
    }

    if (!(settings['online_lookup_enabled'] ?? false)) {
      _showSourcesUnavailable();
      return;
    }
    final hasEnabledSource =
        (settings['source_open_library_enabled'] ?? true) ||
        (settings['source_bnf_enabled'] ?? true);
    if (!hasEnabledSource) {
      _showSourcesUnavailable();
      return;
    }

    await _lookup(query);
  }

  void _showSourcesUnavailable() {
    setState(() {
      _loading = false;
      _sourcesUnavailable = true;
      _searched = true;
    });
  }

  Future<void> _lookup(BookLookupQuery query) async {
    setState(() => _loading = true);
    try {
      final service = ref.read(bookLookupServiceProvider);
      late final List<BookMetadata> books;
      late final Map<MetadataSourceId, MetadataLookupError> failures;
      if (query.kind == BookLookupInputKind.isbn) {
        final BookLookupResult result = await service.lookupByIsbn(
          query.value!,
        );
        books = result.book == null ? [] : [result.book!];
        failures = result.failures;
      } else {
        final result = await service.search(query.value!);
        books = result.books;
        failures = result.failures;
      }
      if (!mounted) return;
      setState(() {
        _books = books;
        _failures = failures;
        _noResults = books.isEmpty && failures.isEmpty;
        _searched = true;
      });
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() {
        _unexpectedError = error;
        _unexpectedStackTrace = stackTrace;
        _searched = true;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSources() async {
    await context.push('/settings/online-sources');
  }

  Future<void> _scanIsbn() async {
    final isbn = await ref.read(isbnScannerProvider).scan(context);
    if (isbn == null || !mounted) {
      return;
    }
    setState(() => _queryController.text = isbn);
    await _search();
  }

  String _sourceName(MetadataSourceId source) =>
      source == MetadataSourceId.bnf ? Strings.bnf : Strings.openLibrary;

  String _failureMessage(MetadataLookupError error) => switch (error) {
    OnlineAccessDisabled() => Strings.onlineErrorDisabled,
    MetadataNetworkUnavailable() => Strings.onlineErrorNetwork,
    MetadataRequestTimedOut() => Strings.onlineErrorTimeout,
    _ => Strings.onlineErrorOther,
  };

  String _sourceAttribution(MetadataSourceId source) =>
      source == MetadataSourceId.bnf
      ? Strings.onlineBnfAttribution
      : Strings.onlineOpenLibraryAttribution;

  Future<void> _showPreview(BookMetadata book) async {
    final otherIsbns = book.isbns.where((isbn) => isbn != book.isbn13).toList();
    final attributions = {book.source, ...book.attributions};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.8,
          builder: (context, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                book.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (book.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(book.subtitle!),
              ],
              const SizedBox(height: 12),
              for (final source in attributions)
                Text(_sourceAttribution(source)),
              if (book.authors.isNotEmpty)
                _previewField(Strings.authors, book.authors.join(', ')),
              if (book.publisher != null)
                _previewField(Strings.publisher, book.publisher!),
              if (book.year != null)
                _previewField(Strings.year, book.year.toString()),
              if (book.isbn13 != null)
                _previewField(Strings.onlineIsbn13, book.isbn13!),
              if (book.pageCount != null)
                _previewField(Strings.pageCount, book.pageCount.toString()),
              if (book.language != null)
                _previewField(Strings.language, book.language!),
              if (book.description != null)
                _previewField(Strings.summary, book.description!),
              if (book.subjects.isNotEmpty)
                _previewField(Strings.onlineSubjects, book.subjects.join(', ')),
              if (otherIsbns.isNotEmpty)
                _previewField(Strings.onlineOtherIsbns, otherIsbns.join(', ')),
              _previewField(Strings.onlineSourceRecordId, book.sourceId),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('use-book-metadata'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.pop(book);
                },
                child: const Text(Strings.onlineUseMetadata),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _previewField(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(value),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref.watch(settingsProvider);
    final resultsHavePartialFailures =
        _books.isNotEmpty && _failures.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.searchOnline)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const ValueKey('online-book-query'),
            controller: _queryController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: Strings.onlineQueryLabel,
              errorText: _inputMessage,
              suffixIcon: IconButton(
                key: const ValueKey('scan-online-isbn'),
                tooltip: Strings.scannerTitle,
                onPressed: _scanIsbn,
                icon: const Icon(Icons.document_scanner),
              ),
            ),
            onSubmitted: (_) => _search(),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('online-book-search'),
            onPressed: _loading ? null : _search,
            icon: const Icon(Icons.search),
            label: const Text(Strings.onlineSearchButton),
          ),
          if (_loading) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
            const Center(child: Text(Strings.loading)),
          ],
          if (_sourcesUnavailable) ...[
            const SizedBox(height: 20),
            const Text(Strings.onlineNoSourceEnabled),
            TextButton(
              onPressed: _openSources,
              child: const Text(Strings.onlineConfigureSources),
            ),
          ],
          if (resultsHavePartialFailures)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                Strings.onlinePartialFailures(
                  _failures.keys.map(_sourceName).toList(),
                ),
              ),
            ),
          if (_searched && _noResults)
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: Text(Strings.onlineNoResults),
            ),
          if (_failures.isNotEmpty) _failureDetails(),
          if (_unexpectedError != null) _unexpectedDetails(),
          for (final book in _books) _resultTile(book),
        ],
      ),
    );
  }

  Widget _failureDetails() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final entry in _failures.entries)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            '${_sourceName(entry.key)} : ${_failureMessage(entry.value)}',
          ),
        ),
      ExpansionTile(
        title: const Text(Strings.backupTechnicalDetails),
        tilePadding: EdgeInsets.zero,
        children: [
          for (final entry in _failures.entries)
            ListTile(
              title: Text(_sourceName(entry.key)),
              subtitle: SelectableText(
                '${entry.value.runtimeType}: ${entry.value}',
              ),
            ),
        ],
      ),
    ],
  );

  Widget _unexpectedDetails() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 12),
        child: Text(Strings.onlineErrorOther),
      ),
      ExpansionTile(
        title: const Text(Strings.backupTechnicalDetails),
        tilePadding: EdgeInsets.zero,
        children: [
          SelectableText(
            '${_unexpectedError.runtimeType}: $_unexpectedError\n'
            '$_unexpectedStackTrace',
          ),
        ],
      ),
    ],
  );

  Widget _resultTile(BookMetadata book) {
    final details = <String>[
      if (book.authors.isNotEmpty) book.authors.join(', '),
      if (book.publisher != null) book.publisher!,
      if (book.year != null) book.year.toString(),
      if (book.isbn13 != null) '${Strings.onlineIsbn13} : ${book.isbn13}',
      _sourceName(book.source),
    ];
    return Card(
      child: ListTile(
        key: ValueKey('online-result-${book.sourceId}'),
        title: Text(book.title),
        subtitle: Text(details.join(' · ')),
        onTap: () => _showPreview(book),
      ),
    );
  }
}

enum _ConsentChoice { allow, refuse, settings }
