import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/video_thumbnail.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';

/// Every published course, newest first.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navHome)),
      body: RefreshableList(
        value: ref.watch(publishedCoursesProvider),
        onRefresh: () => ref.refresh(publishedCoursesProvider.future),
        isEmpty: (list) => list.items.isEmpty,
        empty: MessageView(
          icon: Icons.video_library_outlined,
          message: l10n.homeEmpty,
        ),
        itemCount: (list) => list.items.length + (list.hasMore ? 1 : 0),
        itemBuilder: (context, list, index) => index < list.items.length
            ? _CourseCard(course: list.items[index])
            : _NextPage(list: list),
      ),
    );
  }
}

/// The last row. Showing it loads the next page.
class _NextPage extends ConsumerWidget {
  const _NextPage({required this.list});

  final CourseList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final courses = ref.read(publishedCoursesProvider.notifier);
    if (list.moreFailure case final failure?) {
      return Column(
        children: [
          Text(failureMessage(failure, l10n), textAlign: TextAlign.center),
          TextButton(
            onPressed: courses.loadMore,
            child: Text(l10n.commonRetry),
          ),
        ],
      );
    }
    // Providers must not change while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) courses.loadMore();
    });
    return const Center(child: CircularProgressIndicator());
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course});

  final CourseSummary course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.go(Routes.course(Routes.home, course.id)),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              VideoThumbnail(videoId: course.coverVideoId),
              const SizedBox(height: Spacing.sm),
              CourseText(
                course.title,
                isArabic: course.isArabic,
                style: theme.textTheme.titleMedium,
                maxLines: 2,
              ),
              const SizedBox(height: Spacing.xs),
              Text(l10n.courseBy(course.creatorNickname), style: muted),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.md,
                children: [
                  Text(
                    course.isArabic
                        ? l10n.languageArabic
                        : l10n.languageEnglish,
                    style: muted?.copyWith(color: theme.colorScheme.primary),
                  ),
                  Text(l10n.courseLessons(course.lessonCount), style: muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
