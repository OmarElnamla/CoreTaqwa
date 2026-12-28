import 'package:material_ui/material_ui.dart';

/// Spacing steps. Screens use these instead of raw numbers.
abstract final class Spacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class Radii {
  static const BorderRadius md = BorderRadius.all(Radius.circular(14));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(20));

  /// The lower edge of a colored page header.
  static const BorderRadius header = BorderRadius.vertical(
    bottom: Radius.circular(28),
  );
}

abstract final class Sizes {
  static const double icon = 40;
  static const double maxFormWidth = 480;
  static const Size button = Size.fromHeight(52);
}
