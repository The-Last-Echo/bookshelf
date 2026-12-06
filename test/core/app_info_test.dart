import 'dart:io';

import 'package:bookshelf/core/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appVersion matches the version declared in pubspec.yaml', () async {
    final pubspec = await File('pubspec.yaml').readAsString();
    final version = RegExp(
      r'^version:\s*(\S+)$',
      multiLine: true,
    ).firstMatch(pubspec)?.group(1);

    expect(version, isNotNull);
    expect(appVersion, version);
  });
}
