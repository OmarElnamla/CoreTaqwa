import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'video_thumbnail.dart';

/// A course in a list: its picture at the start, then [title] and [details].
/// [footer] spans the whole row below, for example a progress bar.
///
/// Rows are separated by thin lines, not cards. With large text the picture
/// goes above the text, so that the title is not squeezed.
class CourseRow extends StatelessWidget {
  const CourseRow({
    required this.videoId,
    required this.title,
    this.details = const [],
    this.footer = const [],
    this.onTap,
    super.key,
  });

  final String? videoId;
  final Widget title;
  final List<Widget> details;
  final List<Widget> footer;

  /// Null when the course cannot be opened.
  final VoidCallback? onTap;

  static const thumbnailWidth = 112.0;

  /// From this text size on, the picture goes above the text.
  static const _largeText = 1.6;
  static const _largeThumbnailWidth = 320.0;

  @override
  Widget build(BuildContext context) {
    final isLarge =
        MediaQuery.textScalerOf(context).scale(10) / 10 >= _largeText;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.xs,
      children: [title, ...details],
    );
    final picture = VideoThumbnail(videoId: videoId);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            if (isLarge)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.sm,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _largeThumbnailWidth,
                    ),
                    child: picture,
                  ),
                  text,
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.md,
                children: [
                  SizedBox(width: thumbnailWidth, child: picture),
                  Expanded(child: text),
                ],
              ),
            ...footer,
          ],
        ),
      ),
    );
  }
}
