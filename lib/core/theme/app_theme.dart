import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Colors of the green page headers, which Material has no name for.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({required this.header, required this.onHeader});

  final Color header;
  final Color onHeader;

  static BrandColors of(BuildContext context) =>
      Theme.of(context).extension<BrandColors>()!;

  @override
  BrandColors copyWith({Color? header, Color? onHeader}) => BrandColors(
    header: header ?? this.header,
    onHeader: onHeader ?? this.onHeader,
  );

  @override
  BrandColors lerp(BrandColors? other, double t) => other == null
      ? this
      : BrandColors(
          header: Color.lerp(header, other.header, t)!,
          onHeader: Color.lerp(onHeader, other.onHeader, t)!,
        );
}

/// Deep green on warm ivory, with gold for anything about time.
abstract final class AppTheme {
  static const _seed = Color(0xFF0F766E);
  static const _font = 'IBMPlexSansArabic';

  static ColorScheme _colors(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    return brightness == Brightness.light
        ? base.copyWith(
            primary: const Color(0xFF0B5D56),
            primaryContainer: const Color(0xFFD3EDE8),
            onPrimaryContainer: const Color(0xFF053B36),
            secondaryContainer: const Color(0xFFD3EDE8),
            onSecondaryContainer: const Color(0xFF053B36),
            tertiary: const Color(0xFF7A4F00),
            tertiaryContainer: const Color(0xFFFFE7BF),
            onTertiaryContainer: const Color(0xFF4A2F00),
            surface: const Color(0xFFFAF7F1),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: Colors.white,
            surfaceContainer: const Color(0xFFF4F0E8),
            surfaceContainerHigh: const Color(0xFFEFEAE0),
            surfaceContainerHighest: const Color(0xFFE9E3D7),
            onSurface: const Color(0xFF1B211F),
            onSurfaceVariant: const Color(0xFF55605D),
            outline: const Color(0xFF7C8784),
            outlineVariant: const Color(0xFFE2DCCF),
          )
        : base.copyWith(
            primary: const Color(0xFF86D9CD),
            onPrimary: const Color(0xFF00332E),
            primaryContainer: const Color(0xFF1D4A45),
            onPrimaryContainer: const Color(0xFFC3F0E8),
            secondaryContainer: const Color(0xFF1D4A45),
            onSecondaryContainer: const Color(0xFFC3F0E8),
            tertiary: const Color(0xFFF1C77E),
            tertiaryContainer: const Color(0xFF4B3613),
            onTertiaryContainer: const Color(0xFFFFE2B0),
            surface: const Color(0xFF0F1615),
            surfaceContainerLowest: const Color(0xFF18211F),
            surfaceContainerLow: const Color(0xFF18211F),
            surfaceContainer: const Color(0xFF1D2725),
            surfaceContainerHigh: const Color(0xFF25302E),
            surfaceContainerHighest: const Color(0xFF2F3B38),
            onSurface: const Color(0xFFE6EBE9),
            onSurfaceVariant: const Color(0xFFB3BFBC),
            outline: const Color(0xFF8A9693),
            outlineVariant: const Color(0xFF2E3A37),
          );
  }

  static ThemeData build(Brightness brightness, {required bool isArabic}) {
    final colors = _colors(brightness);
    final base = ThemeData(colorScheme: colors, fontFamily: _font);
    final text = _textTheme(base.textTheme, isArabic: isArabic);
    const buttonShape = RoundedRectangleBorder(borderRadius: Radii.md);
    return base.copyWith(
      extensions: [
        brightness == Brightness.light
            ? const BrandColors(
                header: Color(0xFF0B4F49),
                onHeader: Colors.white,
              )
            : const BrandColors(
                header: Color(0xFF12322F),
                onHeader: Color(0xFFE6F5F2),
              ),
      ],
      textTheme: text,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: colors.onSurface),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainerLowest,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.lg,
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        border: const OutlineInputBorder(borderRadius: Radii.md),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Sizes.button,
          shape: buttonShape,
          textStyle: text.titleSmall,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Sizes.button,
          shape: buttonShape,
          textStyle: text.titleSmall,
          side: BorderSide(color: colors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          textStyle: text.titleSmall,
        ),
      ),
      listTileTheme: ListTileThemeData(iconColor: colors.primary),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        linearMinHeight: 8,
        borderRadius: Radii.md,
        linearTrackColor: colors.surfaceContainerHighest,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surfaceContainerLowest,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerLowest,
        shape: const RoundedRectangleBorder(borderRadius: Radii.lg),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surfaceContainerLowest,
        shape: const RoundedRectangleBorder(borderRadius: Radii.md),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: Radii.md),
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant),
    );
  }

  /// Stronger titles. Arabic gets no space between letters, which would break
  /// its joined writing.
  static TextTheme _textTheme(TextTheme theme, {required bool isArabic}) {
    TextStyle? fix(TextStyle? style, [FontWeight? weight]) =>
        style?.copyWith(fontWeight: weight, letterSpacing: isArabic ? 0 : null);
    return TextTheme(
      displayLarge: fix(theme.displayLarge, FontWeight.w700),
      displayMedium: fix(theme.displayMedium, FontWeight.w700),
      displaySmall: fix(theme.displaySmall, FontWeight.w700),
      headlineLarge: fix(theme.headlineLarge, FontWeight.w700),
      headlineMedium: fix(theme.headlineMedium, FontWeight.w700),
      headlineSmall: fix(theme.headlineSmall, FontWeight.w700),
      titleLarge: fix(theme.titleLarge, FontWeight.w700),
      titleMedium: fix(theme.titleMedium, FontWeight.w600),
      titleSmall: fix(theme.titleSmall, FontWeight.w600),
      bodyLarge: fix(theme.bodyLarge),
      bodyMedium: fix(theme.bodyMedium),
      bodySmall: fix(theme.bodySmall),
      labelLarge: fix(theme.labelLarge, FontWeight.w600),
      labelMedium: fix(theme.labelMedium, FontWeight.w500),
      labelSmall: fix(theme.labelSmall, FontWeight.w500),
    );
  }
}
