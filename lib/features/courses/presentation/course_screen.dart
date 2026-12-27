import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../lessons/presentation/progress_controller.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../domain/course.dart';
import 'course_providers.dart';

/// A course's description and its lessons. Every lesson can be opened.
class CourseScreen extends ConsumerWidget {
  const CourseScreen({
    required this.courseId,
    required this.location,
    super.key,
  });

  final String courseId;

  /// This page's own address, which differs between Home and My Learning.
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(courseProvider(courseId));
    final saved = ref.watch(
      progressControllerProvider.select((state) => state.saved),
    );
    final course = value.value?.withProgress(saved);
    final next = course?.nextLesson;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.courseTitle),
        actions: [
          // Nobody reports or blocks themselves.
          if (course != null &&
              course.creatorId != ref.watch(currentUserIdProvider))
            _ModerationMenu(course: course, location: location),
        ],
      ),
      body: switch (value) {
        AsyncValue(hasValue: true) =>
          course == null
              ? MessageView(
                  icon: Icons.visibility_off_outlined,
                  message: l10n.courseUnavailable,
                )
              : _CourseBody(course: course, location: location),
        AsyncValue(hasError: true, isLoading: false) => ErrorView(
          error: value.error!,
          onRetry: () => ref.invalidate(courseProvider(courseId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
      bottomNavigationBar: next == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(Spacing.md),
              child: FilledButton(
                onPressed: () => context.go(Routes.lesson(location, next.id)),
                child: Text(
                  course!.isStarted ? l10n.commonContinue : l10n.courseStart,
                ),
              ),
            ),
    );
  }
}

enum _MenuAction { report, block }

/// Report the course or block its creator.
class _ModerationMenu extends ConsumerWidget {
  const _ModerationMenu({required this.course, required this.location});

  final Course course;
  final String location;

  Future<void> _block(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.blockTitle(course.creatorNickname),
      body: l10n.blockBody,
      confirm: l10n.blockConfirm,
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(blockedCreatorsProvider.notifier).block(course.creatorId);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.blockDone(course.creatorNickname))),
    );
    // The course can no longer be opened: go back to the list.
    router.go(location.split('/course/').first);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_MenuAction>(
      tooltip: l10n.courseOptions,
      onSelected: (action) => switch (action) {
        _MenuAction.report => context.go(Routes.report(location)),
        _MenuAction.block => _block(context, ref),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _MenuAction.report,
          child: Text(l10n.reportCourse),
        ),
        PopupMenuItem(value: _MenuAction.block, child: Text(l10n.blockConfirm)),
      ],
    );
  }
}

class _CourseBody extends StatelessWidget {
  const _CourseBody({required this.course, required this.location});

  final Course course;
  final String location;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final next = course.nextLesson;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: Spacing.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CourseText(
                course.title,
                isArabic: course.isArabic,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: Spacing.xs),
              Text(
                l10n.courseBy(course.creatorNickname),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (course.description.isNotEmpty) ...[
                const SizedBox(height: Spacing.md),
                CourseText(course.description, isArabic: course.isArabic),
              ],
              if (next == null && course.lessons.isNotEmpty) ...[
                const SizedBox(height: Spacing.md),
                Text(
                  l10n.courseCompleted,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ),
        for (final section in course.sections) ...[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Spacing.md,
              Spacing.lg,
              Spacing.md,
              Spacing.xs,
            ),
            child: CourseText(
              section.title,
              isArabic: course.isArabic,
              style: theme.textTheme.titleMedium,
            ),
          ),
          for (final lesson in section.lessons)
            _LessonTile(
              lesson: lesson,
              isArabic: course.isArabic,
              isNext: lesson.id == next?.id,
              onTap: () => context.go(Routes.lesson(location, lesson.id)),
            ),
        ],
      ],
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.isArabic,
    required this.isNext,
    required this.onTap,
  });

  final Lesson lesson;
  final bool isArabic;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDone = lesson.progress.isCompleted;
    final status = isDone
        ? l10n.lessonCompleted
        : isNext
        ? l10n.lessonNext
        : null;
    return ListTile(
      selected: isNext,
      leading: Icon(isDone ? Icons.check_circle : Icons.play_circle_outline),
      title: CourseText(lesson.title, isArabic: isArabic),
      subtitle: status == null ? null : Text(status),
      onTap: onTap,
    );
  }
}
