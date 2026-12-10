import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../domain/models/metadata_lookup_error.dart';

class HttpFetchResponse {
  const HttpFetchResponse(this.statusCode, this.headers, this.body);
  final int statusCode;
  final Map<String, String> headers;
  final List<int> body;
  String get text => utf8.decode(body, allowMalformed: false);
}

abstract interface class HttpFetcher {
  Future<HttpFetchResponse> get(Uri uri, {required Set<String> allowedHosts});
}

class IoHttpFetcher implements HttpFetcher {
  IoHttpFetcher({
    required this.userAgent,
    this.timeout = const Duration(seconds: 10),
    this.maxBytes = 2 * 1024 * 1024,
    HttpClient? client,
  }) : _client = client ?? HttpClient() {
    _client.userAgent = userAgent;
    _client.autoUncompress = true;
    _client.connectionTimeout = timeout;
  }

  final String userAgent;
  final Duration timeout;
  final int maxBytes;
  final HttpClient _client;

  @override
  Future<HttpFetchResponse> get(Uri uri, {required Set<String> allowedHosts}) =>
      _get(uri, allowedHosts: allowedHosts).timeout(
        timeout,
        onTimeout: () =>
            throw const MetadataRequestTimedOut('Délai réseau dépassé.'),
      );

  Future<HttpFetchResponse> _get(
    Uri uri, {
    required Set<String> allowedHosts,
  }) async {
    var current = uri;
    for (var redirects = 0; redirects <= 5; redirects++) {
      if (current.scheme != 'https' || !allowedHosts.contains(current.host)) {
        throw const MetadataUnexpectedContent(
          'Redirection HTTPS non autorisée.',
        );
      }
      try {
        final request = await _client.getUrl(current).timeout(timeout);
        request.followRedirects = false;
        request.headers.removeAll(HttpHeaders.cookieHeader);
        request.headers.set(HttpHeaders.userAgentHeader, userAgent);
        final response = await request.close().timeout(timeout);
        final contentLength = response.contentLength;
        if (contentLength > maxBytes) {
          await response.drain<void>();
          throw const MetadataResponseTooLarge('Réponse supérieure à 2 Mo.');
        }
        if (response.isRedirect) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          if (location == null || redirects == 5) {
            throw const MetadataUnexpectedContent('Redirection invalide.');
          }
          current = current.resolve(location);
          continue;
        }
        final bytes = <int>[];
        await for (final chunk in response.timeout(timeout)) {
          if (bytes.length + chunk.length > maxBytes) {
            throw const MetadataResponseTooLarge('Réponse supérieure à 2 Mo.');
          }
          bytes.addAll(chunk);
        }
        final headers = <String, String>{};
        response.headers.forEach((key, values) {
          headers[key] = values.join(',');
        });
        return HttpFetchResponse(response.statusCode, headers, bytes);
      } on MetadataLookupError {
        rethrow;
      } on TimeoutException {
        throw const MetadataRequestTimedOut('Délai réseau dépassé.');
      } on SocketException {
        throw const MetadataNetworkUnavailable('Réseau indisponible.');
      } on HttpException {
        throw const MetadataNetworkUnavailable('Réseau indisponible.');
      } on FormatException {
        throw const MetadataUnreadableResponse('Réponse illisible.');
      }
    }
    throw const MetadataUnexpectedContent('Trop de redirections.');
  }

  void close() => _client.close(force: true);
}
