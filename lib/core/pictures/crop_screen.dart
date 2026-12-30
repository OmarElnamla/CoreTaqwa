import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';
import 'picture_picker.dart';

/// Lets the user move, zoom and turn [image] inside a frame. Closes with the
/// chosen [PictureCrop], or with null.
class CropScreen extends StatefulWidget {
  const CropScreen({required this.image, required this.shape, super.key});

  final ui.Image image;
  final CropShape shape;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  static const _maxZoom = 4.0;

  /// Below this height the explanation makes room for the picture.
  static const _shortScreen = 420.0;

  var _turns = 0;
  var _zoom = 1.0;
  late var _center = _size.center(Offset.zero);

  // Where a gesture started.
  var _startZoom = 1.0;
  var _held = Offset.zero;

  /// The size of the picture as it is turned now.
  Size get _size => turnedSize(widget.image, _turns);

  /// The part of the picture inside the frame.
  Rect _source(double zoom) {
    final size = _size;
    final width =
        min(size.width, size.height * widget.shape.aspectRatio) / zoom;
    return Rect.fromCenter(
      center: _center,
      width: width,
      height: width / widget.shape.aspectRatio,
    );
  }

  /// The frame never shows anything outside the picture.
  void _moveTo(Offset center, double zoom) => setState(() {
    _zoom = zoom.clamp(1, _maxZoom);
    final half = _source(_zoom).size / 2;
    _center = Offset(
      center.dx.clamp(half.width, max(half.width, _size.width - half.width)),
      center.dy.clamp(
        half.height,
        max(half.height, _size.height - half.height),
      ),
    );
  });

  void _turn() {
    // What is in the middle stays in the middle.
    final center = Offset(_size.height - _center.dy, _center.dx);
    _turns = (_turns + 1) % 4;
    _moveTo(center, _zoom);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(l10n.cropTitle),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, (source: _source(_zoom), turns: _turns)),
            child: Text(l10n.cropUse),
          ),
          const SizedBox(width: Spacing.sm),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => _stage(constraints.biggest),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _turn,
                    tooltip: l10n.cropRotate,
                    icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
                  ),
                  Expanded(
                    child: Semantics(
                      label: l10n.cropZoom,
                      child: Slider(
                        value: _zoom,
                        min: 1,
                        max: _maxZoom,
                        onChanged: (zoom) => _moveTo(_center, zoom),
                        semanticFormatterCallback: (zoom) =>
                            '${(zoom * 100).round()}%',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (MediaQuery.sizeOf(context).height > _shortScreen)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  0,
                  Spacing.md,
                  Spacing.md,
                ),
                child: Text(
                  l10n.cropHelp,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stage(Size stage) {
    final ratio = widget.shape.aspectRatio;
    final width = max(
      1.0,
      min(
        stage.width - 2 * Spacing.md,
        (stage.height - 2 * Spacing.md) * ratio,
      ),
    );
    final frame = Rect.fromCenter(
      center: stage.center(Offset.zero),
      width: width,
      height: width / ratio,
    );
    double scale() => width / _source(_zoom).width;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (details) {
        _startZoom = _zoom;
        _held = _center + (details.localFocalPoint - frame.center) / scale();
      },
      // The point under the fingers stays under them.
      onScaleUpdate: (details) {
        final zoom = (_startZoom * details.scale).clamp(1.0, _maxZoom);
        final newScale = width / _source(zoom).width;
        _moveTo(
          _held - (details.localFocalPoint - frame.center) / newScale,
          zoom,
        );
      },
      child: ClipRect(
        child: CustomPaint(
          size: stage,
          painter: _CropPainter(
            image: widget.image,
            turns: _turns,
            source: _source(_zoom),
            frame: frame,
            isRound: widget.shape == CropShape.avatar,
            shade: Theme.of(context).colorScheme.surface
                .withValues(alpha: 0.75),
            line: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter({
    required this.image,
    required this.turns,
    required this.source,
    required this.frame,
    required this.isRound,
    required this.shade,
    required this.line,
  });

  final ui.Image image;
  final int turns;
  final Rect source;
  final Rect frame;
  final bool isRound;
  final Color shade;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    paintCrop(canvas, image, (source: source, turns: turns), frame);
    final hole = Path();
    isRound ? hole.addOval(frame) : hole.addRRect(Radii.lg.toRRect(frame));
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(Offset.zero & size),
          hole,
        ),
        Paint()..color = shade,
      )
      ..drawPath(
        hole,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.source != source ||
      old.turns != turns ||
      old.frame != frame ||
      old.shade != shade ||
      old.line != line;
}
