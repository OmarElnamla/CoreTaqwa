import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A thin line that rises towards the end side, with a few circles and a
/// diamond on it: a quiet picture of a learning path. Decoration only.
///
/// It needs [width] of room. Where there is less, such as at very large text,
/// it shows nothing, so that it never runs behind text.
class LearningPath extends StatelessWidget {
  const LearningPath({super.key});

  static const width = 128.0;
  static const height = 44.0;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _PathPainter(
            line: brand.onHeader.withValues(alpha: 0.35),
            done: brand.onHeader.withValues(alpha: 0.7),
            next: colors.tertiaryContainer,
            nextBorder: colors.onTertiaryContainer,
            isRtl: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter({
    required this.line,
    required this.done,
    required this.next,
    required this.nextBorder,
    required this.isRtl,
  });

  final Color line;
  final Color done;
  final Color next;
  final Color nextBorder;
  final bool isRtl;

  /// Along the line from its start (0) to its end (1).
  static const _stops = [0.08, 0.36, 0.64, 0.92];
  static const _radius = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Rises towards the end side, which is the left in Arabic.
    Offset at(double t) {
      final x = _radius + t * (size.width - 2 * _radius);
      final y = size.height - _radius - t * (size.height - 2 * _radius);
      return Offset(isRtl ? size.width - x : x, y);
    }

    canvas.drawLine(
      at(0),
      at(1),
      Paint()
        ..color = line
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final (index, t) in _stops.indexed) {
      final center = at(t);
      switch (index) {
        case 0 || 1:
          canvas.drawCircle(center, _radius, Paint()..color = done);
        case 2:
          final diamond = Path()
            ..moveTo(center.dx, center.dy - _radius - 1)
            ..lineTo(center.dx + _radius + 1, center.dy)
            ..lineTo(center.dx, center.dy + _radius + 1)
            ..lineTo(center.dx - _radius - 1, center.dy)
            ..close();
          canvas
            ..drawPath(diamond, Paint()..color = next)
            ..drawPath(diamond, stroke..color = nextBorder);
        default:
          canvas.drawCircle(center, _radius, stroke..color = done);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.line != line ||
      old.done != done ||
      old.next != next ||
      old.nextBorder != nextBorder ||
      old.isRtl != isRtl;
}
