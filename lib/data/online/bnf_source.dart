import 'package:xml/xml.dart';

import '../../domain/isbn.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/models/metadata_lookup_error.dart';
import '../../domain/models/online_access_policy.dart';
import 'host_rate_limiter.dart';
import 'http_fetcher.dart';

class BnfSource implements MetadataSource {
  BnfSource(this._fetcher, this._limiter, this._policy);
  final HttpFetcher _fetcher;
  final HostRateLimiter _limiter;
  final OnlineAccessPolicy _policy;

  @override
  MetadataSourceId get sourceId => MetadataSourceId.bnf;
  static const _hosts = {'catalogue.bnf.fr'};

  @override
  Future<List<BookMetadata>> lookupByIsbn(String isbn13) async {
    final normalized = normalizeIsbn(isbn13);
    final found = await _search('bib.fuzzyISBN all "$normalized"');
    return found.where((book) => book.hasIsbn13(normalized)).toList();
  }

  @override
  Future<List<BookMetadata>> search(String text) =>
      _search('bib.anywhere="${text.replaceAll('"', ' ')}"');

  Future<List<BookMetadata>> _search(String query) async {
    if (!_policy.canUse('source_bnf_enabled')) {
      throw const OnlineAccessDisabled('La BnF est désactivée.');
    }
    final uri = Uri.https('catalogue.bnf.fr', '/api/SRU', {
      'version': '1.2',
      'operation': 'searchRetrieve',
      'query': query,
      'maximumRecords': '20',
      'recordSchema': 'unimarcXchange',
    });
    await _limiter.waitFor('catalogue.bnf.fr');
    final response = await _fetcher.get(uri, allowedHosts: _hosts);
    if (response.statusCode == 429) {
      throw const MetadataRateLimited('La BnF limite les requêtes.');
    }
    if (response.statusCode >= 500) {
      throw MetadataServerFailure(
        'Erreur du serveur BnF.',
        response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MetadataUnexpectedContent(
        'Réponse BnF inattendue (${response.statusCode}).',
      );
    }
    final XmlDocument document;
    try {
      document = XmlDocument.parse(response.text);
    } on XmlException {
      throw const MetadataUnreadableResponse('XML BnF illisible.');
    } on FormatException {
      throw const MetadataUnreadableResponse('XML BnF illisible.');
    }
    if (_elements(document, 'diagnostic').isNotEmpty &&
        _elements(document, 'records').isEmpty) {
      throw const MetadataUnexpectedContent(
        'La BnF a renvoyé un diagnostic SRU.',
      );
    }
    return _elements(
      document,
      'record',
    ).map(_parseRecord).whereType<BookMetadata>().toList();
  }

  BookMetadata? _parseRecord(XmlElement record) {
    final recordData = _elements(record, 'recordData').firstOrNull;
    if (recordData == null) return null;
    final fields = _elements(recordData, 'datafield');
    List<String> values(String tag, String code) => fields
        .where((field) => field.getAttribute('tag') == tag)
        .expand(
          (field) => _elements(field, 'subfield')
              .where((subfield) => subfield.getAttribute('code') == code)
              .map((subfield) => subfield.innerText.trim()),
        )
        .where((value) => value.isNotEmpty)
        .toList();
    List<String> authorsIn(String tag) => fields
        .where((field) => field.getAttribute('tag') == tag)
        .map((field) {
          final subfields = _elements(field, 'subfield');
          final personalName = subfields
              .where((subfield) => subfield.getAttribute('code') == 'a')
              .firstOrNull
              ?.innerText
              .trim();
          final dates = subfields
              .where((subfield) => subfield.getAttribute('code') == 'b')
              .firstOrNull
              ?.innerText
              .trim();
          return [
            personalName,
            dates,
          ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
        })
        .where((author) => author.isNotEmpty)
        .toList();
    final title = values('200', 'a').firstOrNull;
    if (title == null) return null;
    final structuredAuthors = [
      ...authorsIn('700'),
      ...authorsIn('701'),
      ...authorsIn('702'),
    ];
    final authors = structuredAuthors.isNotEmpty
        ? structuredAuthors
        : [...values('200', 'f'), ...values('200', 'g')];
    final pub =
        values('214', 'c').firstOrNull ?? values('210', 'c').firstOrNull;
    final dateText =
        values('210', 'd').firstOrNull ?? values('214', 'd').firstOrNull;
    final year = dateText == null
        ? null
        : int.tryParse(RegExp(r'\d{4}').firstMatch(dateText)?.group(0) ?? '');
    final extent = values('215', 'a').firstOrNull;
    final pageCount = extent == null
        ? null
        : int.tryParse(RegExp(r'\d+').firstMatch(extent)?.group(0) ?? '');
    final isbns = values(
      '010',
      'a',
    ).map(_validIsbn13).whereType<String>().toSet().toList();
    isbns.addAll(
      values('073', 'a')
          .map(_validEanIsbn13)
          .whereType<String>()
          .where((isbn) => !isbns.contains(isbn)),
    );
    final isbn = isbns.firstOrNull;
    final language = values('101', 'a').firstOrNull;
    final summary = [...values('330', 'a'), ...values('327', 'a')].firstOrNull;
    final id =
        _elements(record, 'record').firstOrNull?.getAttribute('id') ??
        _elements(record, 'recordIdentifier').firstOrNull?.innerText ??
        _elements(record, 'controlfield')
            .where((field) => field.getAttribute('tag') == '001')
            .firstOrNull
            ?.innerText ??
        title;
    return BookMetadata(
      title: title,
      subtitle: values('200', 'e').firstOrNull,
      authors: authors,
      publisher: pub,
      year: year,
      pageCount: pageCount,
      language: language,
      isbn13: isbn,
      isbns: isbns,
      description: summary,
      subjects: [...values('606', 'a'), ...values('610', 'a')],
      source: sourceId,
      sourceId: id,
      attributions: const [MetadataSourceId.bnf],
    );
  }

  String? _validIsbn13(String value) {
    try {
      return normalizeIsbn(value);
    } on InvalidIsbnException {
      return null;
    }
  }

  String? _validEanIsbn13(String value) {
    final ean = value.replaceAll(RegExp(r'[\s-]'), '');
    if (!ean.startsWith('978') && !ean.startsWith('979')) return null;
    try {
      return normalizeIsbn(ean);
    } on InvalidIsbnException {
      return null;
    }
  }

  Iterable<XmlElement> _elements(XmlNode node, String localName) => node
      .descendants
      .whereType<XmlElement>()
      .where((element) => element.name.local == localName);
}
