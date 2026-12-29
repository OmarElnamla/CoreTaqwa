import 'package:material_ui/material_ui.dart';

import '../domain/course_plan.dart';
import 'drag_to_order.dart';

typedef MoveLesson = void Function(LessonPlace from, LessonPlace to);

/// Takes a dragged lesson at [place]. The title of a section is place -1, and
/// makes the lesson the first one.
class LessonDropArea extends StatelessWidget {
  const LessonDropArea({
    required this.place,
    required this.onMove,
    required this.child,
    this.isSameSectionOnly = false,
    super.key,
  });

  final LessonPlace place;
  final MoveLesson onMove;
  final bool isSameSectionOnly;
  final Widget child;

  DropSide? _sideOf(LessonPlace from) {
    if (from.section != place.section) {
      return isSameSectionOnly ? null : DropSide.after;
    }
    if (place.lesson < 0) return from.lesson == 0 ? null : DropSide.after;
    return DropSide.between(from.lesson, place.lesson);
  }

  @override
  Widget build(BuildContext context) => DropArea<LessonPlace>(
    sideOf: _sideOf,
    onDrop: (from) => onMove(from, place),
    child: child,
  );
}
