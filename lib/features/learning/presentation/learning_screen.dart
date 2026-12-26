import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/state_views.dart';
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
      appBar: AppBar(title: Text(l10n.navLearning)),
      body: RefreshableList(
        value: ref.watch(startedCoursesProvider),
        onRefresh: () => ref.refresh(startedCoursesProvider.future),
        isEmpty: (courses) => courses.isEmpty,
        empty: MessageView(
          icon: Icons.menu_book_outlined,
          message: l10n.learningEmpty,
          actions: [
            OutlinedButton(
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

  static const _thumbnailWidth = 120.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = course.title;
    final isComplete = course.completedCount == course.lessonCount;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: title == null
            ? null
            : () => context.go(Routes.course(Routes.learning, course.id)),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _thumbnailWidth,
                child: VideoThumbnail(videoId: course.coverVideoId),
              ),
              const SizedBox(width: Spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title == null)
                      Text(l10n.learningUnavailable)
                    else
                      CourseText(
                        title,
                        isArabic: course.isArabic,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                      ),
                    const SizedBox(height: Spacing.sm),
                    LinearProgressIndicator(
                      value: course.lessonCount == 0
                          ? 0
                          : course.completedCount / course.lessonCount,
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      l10n.learningProgress(
                        course.completedCount,
                        course.lessonCount,
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (title != null) ...[
                      const SizedBox(height: Spacing.sm),
                      Text(
                        isComplete ? l10n.courseCompleted : l10n.commonContinue,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
