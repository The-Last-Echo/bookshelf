import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/theme/app_theme.dart';
import 'package:bookshelf/domain/models/appearance.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('loading surface uses system light brightness', (tester) async {
    await _expectLoadingSurface(
      tester,
      brightness: Brightness.light,
      expectedSurface: lightAppTheme.colorScheme.surface,
    );
  });

  testWidgets('loading surface uses system dark brightness', (tester) async {
    await _expectLoadingSurface(
      tester,
      brightness: Brightness.dark,
      expectedSurface: darkAppTheme.colorScheme.surface,
    );
  });
}

Future<void> _expectLoadingSurface(
  WidgetTester tester, {
  required Brightness brightness,
  required Color expectedSurface,
}) async {
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appearanceProvider.overrideWith(
          (ref) => const Stream<Appearance>.empty(),
        ),
      ],
      child: const BookshelfApp(),
    ),
  );

  expect(
    tester.widget<ColoredBox>(find.byType(ColoredBox)).color,
    expectedSurface,
  );
  expect(find.byType(MaterialApp), findsNothing);
}
