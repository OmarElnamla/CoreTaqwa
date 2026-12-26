import 'package:material_ui/material_ui.dart';

/// Text written by a course creator.
///
/// It reads in the direction of the course language, so punctuation and digits
/// land in the right place, but lines up with the rest of the app.
class CourseText extends StatelessWidget {
  const CourseText(
    this.text, {
    required this.isArabic,
    this.style,
    this.maxLines,
    super.key,
  });

  final String text;
  final bool isArabic;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final direction = isArabic ? TextDirection.rtl : TextDirection.ltr;
    final sameAsApp = direction == Directionality.of(context);
    return Text(
      text,
      textDirection: direction,
      textAlign: sameAsApp ? TextAlign.start : TextAlign.end,
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}
