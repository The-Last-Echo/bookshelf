import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/features/settings/online_sources_screen.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('defaults offline, toggles sources, and persists after rebuild', (
    tester,
  ) async {
    final database = AppDatabase.forTesting();
    addTearDown(database.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    Future<void> showScreen() async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: OnlineSourcesScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    await showScreen();
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, Strings.onlineLookupEnabled),
          )
          .value,
      isFalse,
    );
    final openLibrary = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, Strings.openLibrary),
    );
    expect(openLibrary.value, isTrue);
    expect(openLibrary.onChanged, isNull);

    await tester.tap(
      find.widgetWithText(SwitchListTile, Strings.onlineLookupEnabled),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, Strings.bnf));
    await tester.pumpAndSettle();
    final enabledOpenLibrary = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, Strings.openLibrary),
    );
    expect(enabledOpenLibrary.onChanged, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await showScreen();
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, Strings.onlineLookupEnabled),
          )
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, Strings.bnf),
          )
          .value,
      isFalse,
    );
    await tester.tap(
      find.widgetWithText(SwitchListTile, Strings.onlineLookupEnabled),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, Strings.bnf),
          )
          .onChanged,
      isNull,
    );
  });
}
