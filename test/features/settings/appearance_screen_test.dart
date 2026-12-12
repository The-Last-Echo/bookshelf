import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/domain/models/appearance.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'appearance choices apply immediately and persist after reconstruction',
    (tester) async {
      final database = AppDatabase.forTesting();
      addTearDown(database.close);
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BookshelfApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(Strings.settings).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.appearanceSystem), findsOneWidget);
      expect(find.text(Strings.appearanceLight), findsOneWidget);
      expect(find.text(Strings.appearanceDark), findsOneWidget);
      expect(
        tester
            .widget<SegmentedButton<Appearance>>(
              find.byType(SegmentedButton<Appearance>),
            )
            .selected,
        {Appearance.system},
      );
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.system,
      );

      await tester.tap(find.text(Strings.appearanceLight));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );
      expect(
        tester
            .widget<SegmentedButton<Appearance>>(
              find.byType(SegmentedButton<Appearance>),
            )
            .selected,
        {Appearance.light},
      );

      await tester.tap(find.text(Strings.appearanceSystem));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.system,
      );

      await tester.tap(find.text(Strings.appearanceDark));
      await tester.pumpAndSettle();

      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(
        Theme.of(tester.element(find.byType(NavigationBar))).brightness,
        Brightness.dark,
      );
      expect(
        (await database.select(database.appSettings).getSingle()).value,
        'dark',
      );

      container.invalidate(appearanceProvider);
      await tester.pumpAndSettle();

      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.dark,
      );
      expect(
        Theme.of(tester.element(find.byType(NavigationBar))).brightness,
        Brightness.dark,
      );
    },
  );

  testWidgets('saved dark appearance is used on the first application frame', (
    tester,
  ) async {
    final database = AppDatabase.forTesting();
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await database.close();
    });
    await database
        .into(database.appSettings)
        .insert(AppSettingsCompanion.insert(key: 'appearance', value: 'dark'));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BookshelfApp(),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(NavigationBar), findsOneWidget);
    final actualBrightness = Theme.of(
      tester.element(find.byType(NavigationBar)),
    ).brightness;
    expect(actualBrightness, Brightness.dark);
  });
}
