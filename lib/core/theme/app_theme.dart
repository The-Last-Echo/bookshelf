import 'package:material_ui/material_ui.dart';

import '../../domain/models/appearance.dart';

const forestSeedColor = Color(0xFF2F5D3A);

final lightAppTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: forestSeedColor,
    brightness: Brightness.light,
  ),
  useMaterial3: true,
);

final darkAppTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: forestSeedColor,
    brightness: Brightness.dark,
  ),
  useMaterial3: true,
);

ThemeMode themeModeForAppearance(Appearance appearance) => switch (appearance) {
  Appearance.system => ThemeMode.system,
  Appearance.light => ThemeMode.light,
  Appearance.dark => ThemeMode.dark,
};
