import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';

/// Where a dragged item lands, compared to the item under the finger.
enum DropSide {
  before,
  after;

  /// For two items of the same list. Null when they are the same item.
  static DropSide? between(int from, int to) => from == to
      ? null
      : from < to
      ? after
      : before;
}

/// A copy of [items] with the item at [from] moved to [to].
List<T> reordered<T>(List<T> items, int from, int to) {
  final copy = [...items];
  return copy..insert(to, copy.removeAt(from));
}

/// Picks up [data] when [child] is held, and scrolls the page at its edges.
///
/// Screen readers cannot drag, so a page that uses this also needs buttons.
class DragItem<T extends Object> extends StatefulWidget {
  const DragItem({
    required this.data,
    required this.enabled,
    required this.child,
    super.key,
  });

  final T data;
  final bool enabled;
  final Widget child;

  @override
  State<DragItem<T>> createState() => _DragItemState<T>();
}

class _DragItemState<T extends Object> extends State<DragItem<T>> {
  /// Longer than a tap, shorter than the usual half second.
  static const _hold = Duration(milliseconds: 300);

  /// How close to the edge of the page the finger starts to scroll it.
  static const _edge = 56.0;
  static const _scrollSpeed = 50.0;

  EdgeDraggingAutoScroller? _scroller;
  var _finger = Offset.zero;

  void _start() => _scroller = EdgeDraggingAutoScroller(
    Scrollable.of(context),
    velocityScalar: _scrollSpeed,
    onScrollViewScrolled: _scroll,
  );

  void _scroll() => _scroller?.startAutoScrollIfNecessary(
    Rect.fromCircle(center: _finger, radius: _edge),
  );

  void _stop() {
    _scroller?.stopAutoScroll();
    _scroller = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => LongPressDraggable<T>(
      data: widget.data,
      delay: _hold,
      maxSimultaneousDrags: widget.enabled ? 1 : 0,
      onDragStarted: _start,
      onDragUpdate: (details) {
        _finger = details.globalPosition;
        _scroll();
      },
      onDragEnd: (_) => _stop(),
      feedback: SizedBox(
        width: constraints.maxWidth,
        // A border instead of a shadow: the app has no shadows.
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.md,
            side: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
          child: widget.child,
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: widget.child),
      child: widget.child,
    ),
  );
}

/// A place where a [DragItem] with the same type of data can be dropped.
class DropArea<T extends Object> extends StatelessWidget {
  const DropArea({
    required this.sideOf,
    required this.onDrop,
    required this.child,
    super.key,
  });

  /// Where the line is drawn for this data. Null refuses it.
  final DropSide? Function(T data) sideOf;
  final ValueChanged<T> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<T>(
    onWillAcceptWithDetails: (details) => sideOf(details.data) != null,
    onAcceptWithDetails: (details) => onDrop(details.data),
    builder: (context, dragged, _) {
      final data = dragged.firstOrNull;
      final side = data == null ? null : sideOf(data);
      final color = Theme.of(context).colorScheme.primary;
      final line = BorderSide(color: color, width: 3);
      return Container(
        foregroundDecoration: side == null
            ? const BoxDecoration()
            : BoxDecoration(
                color: color.withValues(alpha: 0.08),
                border: Border(
                  top: side == DropSide.before ? line : BorderSide.none,
                  bottom: side == DropSide.after ? line : BorderSide.none,
                ),
              ),
        child: child,
      );
    },
  );
}
