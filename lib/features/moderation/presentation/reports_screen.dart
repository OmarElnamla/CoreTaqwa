import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/moderation.dart';
import 'moderation_providers.dart';
import 'report_screen.dart';

/// Open reports. Those of one course come together.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  Future<void> _dismiss(BuildContext context, WidgetRef ref, String id) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(openReportsProvider.notifier).dismiss(id);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  Future<void> _removeReview(
    BuildContext context,
    WidgetRef ref,
    Report report,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.reviewDeleteTitle,
      body: l10n.reviewDeleteBody,
      confirm: l10n.reviewDelete,
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(openReportsProvider.notifier).removeReview(report);
      messenger.showSnackBar(SnackBar(content: Text(l10n.reviewDeleted)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  Future<void> _clearProfile(
    BuildContext context,
    WidgetRef ref,
    String userId,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.personClearTitle,
      body: l10n.personClearBody,
      confirm: l10n.personClear,
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(openReportsProvider.notifier).clearProfile(userId);
      messenger.showSnackBar(SnackBar(content: Text(l10n.personCleared)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportsTitle)),
      body: PagedListView(
        value: ref.watch(openReportsProvider),
        onRefresh: () => ref.refresh(openReportsProvider.future),
        onLoadMore: () => ref.read(openReportsProvider.notifier).loadMore(),
        empty: MessageView(icon: Icons.task_alt, message: l10n.reportsEmpty),
        itemBuilder: (report) => _ReportCard(
          report: report,
          onDismiss: () => _dismiss(context, ref, report.id),
          onRemoveReview: () => _removeReview(context, ref, report),
          onClearProfile: (userId) => _clearProfile(context, ref, userId),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    required this.onDismiss,
    required this.onRemoveReview,
    required this.onClearProfile,
  });

  final Report report;
  final VoidCallback onDismiss;
  final VoidCallback onRemoveReview;
  final ValueChanged<String> onClearProfile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            if (report.courseTitle case final title?)
              CourseText(
                title,
                isArabic: report.isArabic,
                style: theme.textTheme.titleMedium,
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Tag(
                icon: Icons.flag_outlined,
                tone: TagTone.error,
                label: reportReasonText(report.reason, l10n),
              ),
            ),
            if (report.details.isNotEmpty) Text(report.details),
            Wrap(
              spacing: Spacing.sm,
              children: [
                if (report.courseId case final courseId?)
                  TextButton(
                    onPressed: () =>
                        context.go(Routes.review(Routes.reports, courseId)),
                    child: Text(l10n.reportOpenCourse),
                  ),
                if (report.reviewUserId != null && report.courseId != null)
                  TextButton(
                    onPressed: onRemoveReview,
                    child: Text(l10n.reviewDelete),
                  ),
                if (report.profileUserId case final userId?) ...[
                  TextButton(
                    onPressed: () =>
                        context.go(Routes.person(Routes.reports, userId)),
                    child: Text(l10n.personTitle),
                  ),
                  TextButton(
                    onPressed: () => onClearProfile(userId),
                    child: Text(l10n.personClear),
                  ),
                ],
                TextButton(
                  onPressed: onDismiss,
                  child: Text(l10n.reportDismiss),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
