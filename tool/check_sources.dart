import 'dart:io';

import 'package:bookshelf/core/app_info.dart';
import 'package:bookshelf/data/online/bnf_source.dart';
import 'package:bookshelf/data/online/host_rate_limiter.dart';
import 'package:bookshelf/data/online/http_fetcher.dart';
import 'package:bookshelf/data/online/open_library_source.dart';
import 'package:bookshelf/domain/models/metadata_lookup_error.dart';
import 'package:bookshelf/domain/models/online_access_policy.dart';

Future<void> main() async {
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
  final sources = [
    OpenLibrarySource(fetcher, limiter, policy),
    BnfSource(fetcher, limiter, policy),
  ];

  for (final source in sources) {
    try {
      final records = await source.lookupByIsbn('9782070360024');
      stdout.writeln('${source.sourceId.name}: ${records.length} notice(s)');
      for (final record in records.take(2)) {
        stdout.writeln('  ${record.title} — ${record.sourceId}');
      }
    } on MetadataLookupError catch (error) {
      stderr.writeln(
        '${source.sourceId.name}: ${error.runtimeType}: ${error.message}',
      );
    }
  }
  fetcher.close();
}
