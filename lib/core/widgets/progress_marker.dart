import 'package:material_ui/material_ui.dart';

/// What a row in a course is: a lesson is a circle, a separate quiz a diamond.
enum MarkerShape { circle, diamond }

enum MarkerState { done, next, todo }

/// One small sign for the kind and the state of an item in a course.
///
/// Decoration only: the row next to it says the same in words, such as
/// "Lesson complete", "Next" or "Quiz", for screen readers and for people who
/// cannot tell the colors apart.
class ProgressMarker extends StatelessWidget {
  const ProgressMarker({required this.shape, required this.state, super.key});

  final MarkerShape shape;
  final MarkerState state;

  static const size = 24.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (fill, border) = switch (state) {
      MarkerState.done => (colors.primary, colors.primary),
      MarkerState.next => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      MarkerState.todo => (null, colors.outline),
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _MarkerPainter(shape: shape, fill: fill, border: border),
          child: state == MarkerState.done
              ? Icon(Icons.check, size: 16, color: colors.onPrimary)
              : null,
        ),
      ),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter({
    required this.shape,
    required this.fill,
    required this.border,
  });

  final MarkerShape shape;
  final Color? fill;
  final Color border;

  static const _stroke = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final path = switch (shape) {
      MarkerShape.circle =>
        Path()..addOval(
          Rect.fromCircle(center: center, radius: size.width / 2 - 1),
        ),
      // A square turned by 45 degrees, with its corners at the edges.
      MarkerShape.diamond => () {
        final r = size.width / 2 - 1;
        return Path()
          ..moveTo(center.dx, center.dy - r)
          ..lineTo(center.dx + r, center.dy)
          ..lineTo(center.dx, center.dy + r)
          ..lineTo(center.dx - r, center.dy)
          ..close();
      }(),
    };
    if (fill case final fill?) {
      canvas.drawPath(path, Paint()..color = fill);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.shape != shape || old.fill != fill || old.border != border;
}
