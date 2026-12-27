import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'creator_providers.dart';

class CourseStatusLabel extends StatelessWidget {
  const CourseStatusLabel({required this.status, super.key});

  final CourseStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, label, color) = switch (status) {
      CourseStatus.draft => (
        Icons.edit_outlined,
        l10n.statusDraft,
        colors.onSurfaceVariant,
      ),
      CourseStatus.pendingReview => (
        Icons.hourglass_empty,
        l10n.statusPending,
        colors.tertiary,
      ),
      CourseStatus.published => (
        Icons.public,
        l10n.statusPublished,
        colors.primary,
      ),
      CourseStatus.rejected => (
        Icons.error_outline,
        l10n.statusRejected,
        colors.error,
      ),
    };
    return Row(
      children: [
        Icon(icon, size: Spacing.md, color: color),
        const SizedBox(width: Spacing.sm),
        Expanded(
          child: Text(label, style: TextStyle(color: color)),
        ),
      ],
    );
  }
}

/// What the admin wrote. Shown as typed, in either language.
class RejectionReason extends StatelessWidget {
  const RejectionReason({required this.reason, super.key});

  final String reason;

  @override
  Widget build(BuildContext context) =>
      Text(AppLocalizations.of(context).creatorRejectionReason(reason));
}

/// Loads a course for an editing screen, which must be allowed to change it.
class EditableCourseLoader extends ConsumerWidget {
  const EditableCourseLoader({
    required this.courseId,
    required this.title,
    required this.builder,
    super.key,
  });

  final String courseId;
  final String title;

  /// Builds the whole screen. Null when the part to edit no longer exists.
  final Widget? Function(ManagedCourse course) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(managedCourseProvider(courseId));
    final course = value.value;
    if (course != null && course.status.isEditable) {
      final screen = builder(course);
      if (screen != null) return screen;
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: value.hasValue
          ? MessageView(
              icon: Icons.lock_outline,
              message: course == null || course.status.isEditable
                  ? l10n.courseUnavailable
                  : l10n.creatorLocked,
            )
          : value.hasError && !value.isLoading
          ? ErrorView(
              error: value.error!,
              onRetry: () => ref.invalidate(managedCourseProvider(courseId)),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
