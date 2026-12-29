import 'package:material_ui/material_ui.dart';

/// The colors a creator can choose for the page of a course. The server uses
/// the same names. Every pair has a contrast far above 4.5:1.
enum IntroColor {
  teal(0xFFD3E5E3, 0xFF1F4A4E, 0xFF1D3235, 0xFFC9E6E4),
  blue(0xFFD9E4F2, 0xFF22405F, 0xFF1E2F42, 0xFFCFE0F5),
  plum(0xFFEADFEC, 0xFF4F2F57, 0xFF35263A, 0xFFEBD7F0),
  clay(0xFFF3E0D6, 0xFF5F321D, 0xFF40291E, 0xFFF5D9CA),
  olive(0xFFE6E9D2, 0xFF424A1C, 0xFF2F3420, 0xFFE3E8C4),
  slate(0xFFE0E4E8, 0xFF333F49, 0xFF2A3238, 0xFFDCE4EA);

  const IntroColor(this._light, this._onLight, this._dark, this._onDark);

  static IntroColor fromCode(String code) =>
      values.asNameMap()[code] ?? IntroColor.teal;

  final int _light;
  final int _onLight;
  final int _dark;
  final int _onDark;

  Color background(BuildContext context) =>
      Color(_isDark(context) ? _dark : _light);
  Color foreground(BuildContext context) =>
      Color(_isDark(context) ? _onDark : _onLight);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;
}
