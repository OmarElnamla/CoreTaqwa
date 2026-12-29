import 'package:material_ui/material_ui.dart';

/// The color of the page of a course: one of the app's own, which has a light
/// and a dark version, or any other one, which looks the same in both themes.
@immutable
class IntroColor {
  const IntroColor._(
    this.code,
    this._light,
    this._onLight,
    this._dark,
    this._onDark,
  );

  /// Any color. The text on it is black or white, whichever is easier to read,
  /// so that the contrast is always at least 4.5:1.
  factory IntroColor.custom(Color color) {
    final value = 0xFF000000 | color.toARGB32();
    final luminance = Color(value).computeLuminance();
    final text = (luminance + 0.05) / 0.05 >= 1.05 / (luminance + 0.05)
        ? 0xFF000000
        : 0xFFFFFFFF;
    final code = '#${hexOf(color)}';
    return IntroColor._(code, value, text, value, text);
  }

  /// The server uses the same names, or a code such as #2F6F73.
  factory IntroColor.fromCode(String code) {
    for (final preset in presets) {
      if (preset.code == code) return preset;
    }
    final color = colorFromHex(code);
    return color == null ? teal : IntroColor.custom(color);
  }

  static const teal = IntroColor._(
    'teal',
    0xFFD3E5E3,
    0xFF1F4A4E,
    0xFF1D3235,
    0xFFC9E6E4,
  );
  static const blue = IntroColor._(
    'blue',
    0xFFD9E4F2,
    0xFF22405F,
    0xFF1E2F42,
    0xFFCFE0F5,
  );
  static const plum = IntroColor._(
    'plum',
    0xFFEADFEC,
    0xFF4F2F57,
    0xFF35263A,
    0xFFEBD7F0,
  );
  static const clay = IntroColor._(
    'clay',
    0xFFF3E0D6,
    0xFF5F321D,
    0xFF40291E,
    0xFFF5D9CA,
  );
  static const olive = IntroColor._(
    'olive',
    0xFFE6E9D2,
    0xFF424A1C,
    0xFF2F3420,
    0xFFE3E8C4,
  );
  static const slate = IntroColor._(
    'slate',
    0xFFE0E4E8,
    0xFF333F49,
    0xFF2A3238,
    0xFFDCE4EA,
  );
  static const presets = [teal, blue, plum, clay, olive, slate];

  /// What the server saves.
  final String code;
  final int _light;
  final int _onLight;
  final int _dark;
  final int _onDark;

  bool get isPreset => !code.startsWith('#');

  Color background(BuildContext context) =>
      Color(_isDark(context) ? _dark : _light);
  Color foreground(BuildContext context) =>
      Color(_isDark(context) ? _onDark : _onLight);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  @override
  bool operator ==(Object other) => other is IntroColor && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

/// Six capital letters and digits, such as 2F6F73.
String hexOf(Color color) => (color.toARGB32() & 0xFFFFFF)
    .toRadixString(16)
    .padLeft(6, '0')
    .toUpperCase();

/// Null when [text] is not a color code, with or without #.
Color? colorFromHex(String text) {
  final match = RegExp(r'^#?([0-9A-Fa-f]{6})$').firstMatch(text.trim());
  return match == null
      ? null
      : Color(0xFF000000 | int.parse(match[1]!, radix: 16));
}
