import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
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
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onDismiss});

  final Report report;
  final VoidCallback onDismiss;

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
