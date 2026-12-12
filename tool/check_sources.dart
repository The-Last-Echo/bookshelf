import 'dart:io';

import 'package:bookshelf/core/app_info.dart';
import 'package:bookshelf/data/online/bnf_source.dart';
import 'package:bookshelf/data/online/host_rate_limiter.dart';
import 'package:bookshelf/data/online/http_fetcher.dart';
import 'package:bookshelf/data/online/open_library_source.dart';
import 'package:bookshelf/domain/models/metadata_lookup_error.dart';
import 'package:bookshelf/domain/models/online_access_policy.dart';
import 'package:bookshelf/domain/isbn.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.length > 1) {
    stderr.writeln('Usage: dart run tool/check_sources.dart [ISBN]');
    exitCode = 64;
    return;
  }
  final String controlIsbn;
  try {
    controlIsbn = normalizeIsbn(
      arguments.isEmpty ? '9782070555536' : arguments.single,
    );
  } on InvalidIsbnException {
    stderr.writeln('ISBN invalide.');
    exitCode = 64;
    return;
  }
  final fetcher = IoHttpFetcher(
    userAgent:
        'Bookshelf/$appVersion (+https://github.com/the-last-echo/bookshelf)',
  );
  const policy = OnlineAccessPolicy(
    onlineLookupEnabled: true,
    sourceSettings: {
      'source_open_library_enabled': true,
      'source_bnf_enabled': true,
    },
  );
  final limiter = HostRateLimiter();
  var failed = false;
  final openLibrary = OpenLibrarySource(fetcher, limiter, policy);
  try {
    final records = await openLibrary.lookupByIsbn(controlIsbn);
    final matching = records.where((record) => record.hasIsbn13(controlIsbn));
    if (matching.isEmpty) {
      failed = true;
      stdout.writeln(
        'openLibrary: ÉCHEC — aucune notice ne porte l’ISBN $controlIsbn.',
      );
    } else {
      stdout.writeln(
        'openLibrary: OK — ${matching.length} notice(s) pour $controlIsbn : '
        '${matching.first.title}',
      );
    }
  } on MetadataLookupError catch (error) {
    failed = true;
    stdout.writeln(
      'openLibrary: ÉCHEC — ${error.runtimeType}: ${error.message}',
    );
  }

  final bnf = BnfSource(fetcher, limiter, policy);
  try {
    final records = await bnf.lookupByIsbn(controlIsbn);
    final matching = records.where((record) => record.hasIsbn13(controlIsbn));
    if (matching.isEmpty) {
      failed = true;
      stdout.writeln(
        'bnf: ÉCHEC — aucune notice ne porte '
        'l’ISBN $controlIsbn.',
      );
    } else {
      stdout.writeln(
        'bnf: OK — ${matching.length} notice(s) '
        'portant $controlIsbn : ${matching.first.title}',
      );
    }
  } on MetadataLookupError catch (error) {
    failed = true;
    stdout.writeln('bnf: ÉCHEC — ${error.runtimeType}: ${error.message}');
  }
  fetcher.close();
  if (failed) exitCode = 1;
}
