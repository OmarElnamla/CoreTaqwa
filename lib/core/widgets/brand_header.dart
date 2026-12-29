import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The top of a page. It reaches behind the status bar, so its page needs no
/// app bar.
class BrandHeader extends StatelessWidget {
  const BrandHeader({required this.child, this.hasPattern = false, super.key});

  final Widget child;

  /// The eight-pointed stars. Only on the first pages a person sees.
  final bool hasPattern;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: Radii.header,
    child: BrandBackground(
      hasPattern: hasPattern,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.md,
            Spacing.md,
            Spacing.lg,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// The color, and the pattern if asked. Text inside uses onHeader.
class BrandBackground extends StatelessWidget {
  const BrandBackground({
    required this.child,
    this.hasPattern = false,
    super.key,
  });

  final Widget child;
  final bool hasPattern;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    // This can reach behind the clock and battery signs: dark ones on the pale
    // header, light ones in the dark theme.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: brand.header,
        textStyle: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: brand.onHeader),
        child: hasPattern
            ? CustomPaint(
                painter: _StarPattern(brand.onHeader.withValues(alpha: 0.05)),
                child: child,
              )
            : child,
      ),
    );
  }
}

class _StarPattern extends CustomPainter {
  const _StarPattern(this.color);

  final Color color;

  static const _step = 72.0;
  static const _radius = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.clipRect(Offset.zero & size);
    // Two squares, one turned by 45 degrees, make the star.
    final square = Rect.fromCircle(center: Offset.zero, radius: _radius);
    for (var row = 0; row * _step < size.height + _step; row++) {
      final shift = row.isOdd ? _step / 2 : 0.0;
      for (var x = shift; x < size.width + _step; x += _step) {
        canvas
          ..save()
          ..translate(x, row * _step)
          ..drawRect(square, paint)
          ..rotate(pi / 4)
          ..drawRect(square, paint)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_StarPattern oldDelegate) => oldDelegate.color != color;
}
