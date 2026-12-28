import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/brand_title.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/progress_summary.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/video_thumbnail.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';

/// The courses the user has started.
class LearningScreen extends ConsumerWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: RefreshableList(
        header: BrandTitle(l10n.navLearning),
        value: ref.watch(startedCoursesProvider),
        onRefresh: () => ref.refresh(startedCoursesProvider.future),
        isEmpty: (courses) => courses.isEmpty,
        empty: MessageView(
          icon: Icons.menu_book_outlined,
          message: l10n.learningEmpty,
          actions: [
            FilledButton(
              onPressed: () => context.go(Routes.home),
              child: Text(l10n.learningBrowse),
            ),
          ],
        ),
        itemCount: (courses) => courses.length,
        itemBuilder: (_, courses, index) =>
            _StartedCourseCard(course: courses[index]),
      ),
    );
  }
}

class _StartedCourseCard extends StatelessWidget {
  const _StartedCourseCard({required this.course});

  final StartedCourse course;

  static const _thumbnailWidth = 112.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = course.title;
    final canOpen = title != null && !course.isClosed;
    final isComplete = course.completedCount == course.lessonCount;
    return Card(
      child: InkWell(
        onTap: canOpen
            ? () => context.go(Routes.course(Routes.learning, course.id))
            : null,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.md,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Spacing.md,
                children: [
                  SizedBox(
                    width: _thumbnailWidth,
                    child: VideoThumbnail(videoId: course.coverVideoId),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Spacing.sm,
                      children: [
                        if (title == null)
                          Text(l10n.learningUnavailable)
                        else
                          CourseText(
                            title,
                            isArabic: course.isArabic,
                            style: theme.textTheme.titleMedium,
                            maxLines: 3,
                          ),
                        if (course.isClosed)
                          Tag(
                            icon: Icons.lock_clock_outlined,
                            tone: TagTone.time,
                            label: l10n.courseClosed,
                          )
                        else if (course.opensAt case final opensAt?)
                          OpeningTag(opensAt: opensAt)
                        else if (course.closesAt case final closesAt?)
                          ClosingTag(closesAt: closesAt),
                      ],
                    ),
                  ),
                ],
              ),
              if (course.isClosed) Text(l10n.learningClosed),
              ProgressSummary(
                done: course.completedCount,
                total: course.lessonCount,
              ),
              if (canOpen && course.opensAt == null)
                Text(
                  isComplete ? l10n.courseCompleted : l10n.commonContinue,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
