import 'dart:math';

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
  static const BorderRadius md = BorderRadius.all(Radius.circular(10));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(12));

  /// The lower edge of a page header: a straight line.
  static const BorderRadius header = BorderRadius.zero;
}

/// When a page has room for more than a phone shows.
abstract final class Layout {
  static const double _wide = 720;

  /// Tabs at the side and lists in two columns. Larger text needs more room.
  static bool isWide(BuildContext context, double width) =>
      width >= _wide * max(1, MediaQuery.textScalerOf(context).scale(10) / 10);

  /// Two panes next to each other: a tablet or phone held sideways.
  static bool hasTwoPanes(BuildContext context, BoxConstraints constraints) =>
      constraints.maxWidth > constraints.maxHeight &&
      isWide(context, constraints.maxWidth);

  /// How much of the width the first of two panes gets.
  static const double firstPane = 0.5;
}

/// Short movements that answer a touch.
abstract final class Motion {
  /// None at all when the phone asks for less movement.
  static Duration quick(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 180);
}

abstract final class Sizes {
  static const double icon = 40;
  static const double maxFormWidth = 480;
  static const Size button = Size.fromHeight(52);
}
