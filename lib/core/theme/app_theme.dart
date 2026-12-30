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

/// Calm blue-green on pale surfaces, with muted gold for anything about time.
/// Color marks only what matters: the main button, the next lesson, the tab.
abstract final class AppTheme {
  static const _seed = Color(0xFF2F6F73);
  static const _font = 'IBMPlexSansArabic';

  static ColorScheme _colors(Brightness brightness) {
    final base = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    return brightness == Brightness.light
        ? base.copyWith(
            primary: const Color(0xFF2F6F73),
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFDDEBEA),
            onPrimaryContainer: const Color(0xFF1F4A4E),
            secondaryContainer: const Color(0xFFDDEBEA),
            onSecondaryContainer: const Color(0xFF1F4A4E),
            tertiary: const Color(0xFF6B5518),
            tertiaryContainer: const Color(0xFFF1E6C8),
            onTertiaryContainer: const Color(0xFF4A3A0C),
            error: const Color(0xFF9C4A36),
            onError: Colors.white,
            errorContainer: const Color(0xFFF6E3DC),
            onErrorContainer: const Color(0xFF5C2416),
            surface: const Color(0xFFF7FAFA),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: Colors.white,
            surfaceContainer: const Color(0xFFEDF4F3),
            surfaceContainerHigh: const Color(0xFFE3EDEC),
            surfaceContainerHighest: const Color(0xFFDCE9E7),
            onSurface: const Color(0xFF21393D),
            onSurfaceVariant: const Color(0xFF4C6265),
            outline: const Color(0xFF6A8588),
            outlineVariant: const Color(0xFFD5E0DF),
          )
        : base.copyWith(
            primary: const Color(0xFF93C9C8),
            onPrimary: const Color(0xFF0F3335),
            primaryContainer: const Color(0xFF26494C),
            onPrimaryContainer: const Color(0xFFC9E6E4),
            secondaryContainer: const Color(0xFF26494C),
            onSecondaryContainer: const Color(0xFFC9E6E4),
            tertiary: const Color(0xFFE3CF95),
            tertiaryContainer: const Color(0xFF463C1E),
            onTertiaryContainer: const Color(0xFFF3E4B8),
            error: const Color(0xFFE8A793),
            onError: const Color(0xFF4A1A0E),
            errorContainer: const Color(0xFF5A2C20),
            onErrorContainer: const Color(0xFFF6D9CF),
            surface: const Color(0xFF121B1D),
            surfaceContainerLowest: const Color(0xFF1A2527),
            surfaceContainerLow: const Color(0xFF1A2527),
            surfaceContainer: const Color(0xFF1F2C2E),
            surfaceContainerHigh: const Color(0xFF273638),
            surfaceContainerHighest: const Color(0xFF314244),
            onSurface: const Color(0xFFE3ECEB),
            onSurfaceVariant: const Color(0xFFAFC0C0),
            outline: const Color(0xFF849A9B),
            outlineVariant: const Color(0xFF2E3E40),
          );
  }

  static ThemeData build(Brightness brightness, {required bool isArabic}) {
    final colors = _colors(brightness);
    final base = ThemeData(colorScheme: colors, fontFamily: _font);
    final text = _textTheme(base.textTheme, isArabic: isArabic);
    const buttonShape = RoundedRectangleBorder(borderRadius: Radii.md);
    return base.copyWith(
      extensions: [
        // Text on a header always uses onHeader: primary is too faint there.
        brightness == Brightness.light
            ? const BrandColors(
                header: Color(0xFFD3E5E3),
                onHeader: Color(0xFF21393D),
              )
            : const BrandColors(
                header: Color(0xFF1D3235),
                onHeader: Color(0xFFE3ECEB),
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
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Sizes.button,
          shape: buttonShape,
          textStyle: text.labelLarge,
          side: BorderSide(color: colors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          textStyle: text.labelLarge,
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
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colors.surfaceContainerLowest,
        elevation: 0,
        minWidth: 88,
        selectedLabelTextStyle: text.labelMedium?.copyWith(
          color: colors.onSurface,
        ),
        unselectedLabelTextStyle: text.labelMedium?.copyWith(
          color: colors.onSurfaceVariant,
        ),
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

  /// Quiet weights: 600 for titles, 500 for labels and buttons. Arabic gets no space between letters, which would break
  /// its joined writing.
  static TextTheme _textTheme(TextTheme theme, {required bool isArabic}) {
    TextStyle? fix(TextStyle? style, [FontWeight? weight]) =>
        style?.copyWith(fontWeight: weight, letterSpacing: isArabic ? 0 : null);
    return TextTheme(
      displayLarge: fix(theme.displayLarge, FontWeight.w600),
      displayMedium: fix(theme.displayMedium, FontWeight.w600),
      displaySmall: fix(theme.displaySmall, FontWeight.w600),
      headlineLarge: fix(theme.headlineLarge, FontWeight.w600),
      headlineMedium: fix(theme.headlineMedium, FontWeight.w600),
      headlineSmall: fix(theme.headlineSmall, FontWeight.w600),
      titleLarge: fix(theme.titleLarge, FontWeight.w600),
      titleMedium: fix(theme.titleMedium, FontWeight.w600),
      titleSmall: fix(theme.titleSmall, FontWeight.w600),
      bodyLarge: fix(theme.bodyLarge),
      bodyMedium: fix(theme.bodyMedium),
      bodySmall: fix(theme.bodySmall),
      labelLarge: fix(theme.labelLarge, FontWeight.w500),
      labelMedium: fix(theme.labelMedium, FontWeight.w500),
      labelSmall: fix(theme.labelSmall, FontWeight.w500),
    );
  }
}
