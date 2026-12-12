import 'package:bookshelf/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('light and dark themes use the same seed and Material 3', () {
    expect(
      lightAppTheme.colorScheme,
      ColorScheme.fromSeed(
        seedColor: forestSeedColor,
        brightness: Brightness.light,
      ),
    );
    expect(
      darkAppTheme.colorScheme,
      ColorScheme.fromSeed(
        seedColor: forestSeedColor,
        brightness: Brightness.dark,
      ),
    );
    expect(lightAppTheme.colorScheme.brightness, Brightness.light);
    expect(darkAppTheme.colorScheme.brightness, Brightness.dark);
    expect(lightAppTheme.useMaterial3, isTrue);
    expect(darkAppTheme.useMaterial3, isTrue);
  });

  test('principal color pairs meet WCAG AA in both themes', () {
    for (final theme in [lightAppTheme, darkAppTheme]) {
      final scheme = theme.colorScheme;
      final pairs = <(String, Color, Color)>[
        ('onSurface/surface', scheme.onSurface, scheme.surface),
        ('onPrimary/primary', scheme.onPrimary, scheme.primary),
        ('onSecondary/secondary', scheme.onSecondary, scheme.secondary),
        ('onTertiary/tertiary', scheme.onTertiary, scheme.tertiary),
        ('onError/error', scheme.onError, scheme.error),
        ('onSurfaceVariant/surface', scheme.onSurfaceVariant, scheme.surface),
        (
          'onPrimaryContainer/primaryContainer',
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
        (
          'onSecondaryContainer/secondaryContainer',
          scheme.onSecondaryContainer,
          scheme.secondaryContainer,
        ),
        (
          'onTertiaryContainer/tertiaryContainer',
          scheme.onTertiaryContainer,
          scheme.tertiaryContainer,
        ),
      ];

      for (final (name, foreground, background) in pairs) {
        expect(
          _contrastRatio(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '${scheme.brightness.name}: $name',
        );
      }
    }
  });
}

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
