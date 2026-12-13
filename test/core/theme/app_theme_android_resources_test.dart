import 'dart:io';

import 'package:bookshelf/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

void main() {
  test('Android launch backgrounds match the Flutter theme surfaces', () async {
    final lightColors = await _readResources(
      'android/app/src/main/res/values/colors.xml',
    );
    final darkColors = await _readResources(
      'android/app/src/main/res/values-night/colors.xml',
    );

    expect(
      _readColor(lightColors, 'splash_background'),
      lightAppTheme.colorScheme.surface.toARGB32(),
    );
    expect(
      _readColor(darkColors, 'splash_background'),
      darkAppTheme.colorScheme.surface.toARGB32(),
    );

    for (final path in [
      'android/app/src/main/res/values/styles.xml',
      'android/app/src/main/res/values-night/styles.xml',
    ]) {
      final resources = await _readResources(path);
      expect(
        _readItem(
          _readStyle(resources, 'LaunchTheme'),
          'android:windowBackground',
        ),
        '@drawable/launch_background',
      );
      expect(
        _readItem(
          _readStyle(resources, 'NormalTheme'),
          'android:windowBackground',
        ),
        '@color/splash_background',
      );
    }

    for (final path in [
      'android/app/src/main/res/drawable/launch_background.xml',
      'android/app/src/main/res/drawable-v21/launch_background.xml',
    ]) {
      final resources = await _readResources(path);
      expect(
        resources
            .findAllElements('item')
            .first
            .getAttribute('android:drawable'),
        '@color/splash_background',
      );
    }

    for (final path in [
      'android/app/src/main/res/values-v31/styles.xml',
      'android/app/src/main/res/values-night-v31/styles.xml',
    ]) {
      final resources = await _readResources(path);
      expect(
        _readItem(
          _readStyle(resources, 'LaunchTheme'),
          'android:windowSplashScreenBackground',
        ),
        '@color/splash_background',
      );
      expect(
        _readItem(
          _readStyle(resources, 'NormalTheme'),
          'android:windowBackground',
        ),
        '@color/splash_background',
      );
    }
  });
}

Future<XmlDocument> _readResources(String path) async =>
    XmlDocument.parse(await File(path).readAsString());

XmlElement _readStyle(XmlDocument resources, String name) => resources
    .findAllElements('style')
    .singleWhere((style) => style.getAttribute('name') == name);

String _readItem(XmlElement style, String name) => style
    .findElements('item')
    .singleWhere((item) => item.getAttribute('name') == name)
    .innerText
    .trim();

int _readColor(XmlDocument resources, String name) {
  final value = resources
      .findAllElements('color')
      .singleWhere((color) => color.getAttribute('name') == name)
      .innerText
      .trim();
  return int.parse(value.substring(1), radix: 16);
}
