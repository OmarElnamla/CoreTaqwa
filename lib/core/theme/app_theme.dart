import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class AppTheme {
  static const _seed = Color(0xFF0F766E);
  static const _font = 'IBMPlexSansArabic';

  static ThemeData build(Brightness brightness, {required bool isArabic}) {
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seed,
        brightness: brightness,
      ),
      fontFamily: _font,
    );
    return base.copyWith(
      // Spacing between letters breaks joined Arabic writing.
      textTheme: isArabic ? _withoutLetterSpacing(base.textTheme) : null,
      inputDecorationTheme: const InputDecorationThemeData(
        border: OutlineInputBorder(borderRadius: Radii.md),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: Sizes.button),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: Sizes.button),
      ),
    );
  }

  static TextTheme _withoutLetterSpacing(TextTheme theme) {
    TextStyle? fix(TextStyle? style) => style?.copyWith(letterSpacing: 0);
    return TextTheme(
      displayLarge: fix(theme.displayLarge),
      displayMedium: fix(theme.displayMedium),
      displaySmall: fix(theme.displaySmall),
      headlineLarge: fix(theme.headlineLarge),
      headlineMedium: fix(theme.headlineMedium),
      headlineSmall: fix(theme.headlineSmall),
      titleLarge: fix(theme.titleLarge),
      titleMedium: fix(theme.titleMedium),
      titleSmall: fix(theme.titleSmall),
      bodyLarge: fix(theme.bodyLarge),
      bodyMedium: fix(theme.bodyMedium),
      bodySmall: fix(theme.bodySmall),
      labelLarge: fix(theme.labelLarge),
      labelMedium: fix(theme.labelMedium),
      labelSmall: fix(theme.labelSmall),
    );
  }
}
