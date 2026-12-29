import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/moderation_repository.dart';
import '../domain/moderation.dart';

/// A learner tells the admins what is wrong with a course.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({
    required this.courseId,
    required this.courseLocation,
    super.key,
  });

  final String courseId;

  /// The course page to go back to.
  final String courseLocation;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> with SubmitState {
  final _details = TextEditingController();
  ReportReason? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).reportSent;
    final sent = await submit(
      () => ref
          .read(moderationRepositoryProvider)
          .report(widget.courseId, _reason!, _details.text),
    );
    if (!sent || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
    context.go(widget.courseLocation);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FormPage(
      title: l10n.reportCourse,
      children: [
        Text(l10n.reportIntro),
        RadioGroup<ReportReason>(
          groupValue: _reason,
          onChanged: (value) => setState(() => _reason = value),
          child: Column(
            children: [
              for (final reason in ReportReason.forCourses)
                RadioListTile<ReportReason>(
                  value: reason,
                  title: Text(reportReasonText(reason, l10n)),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        TextField(
          controller: _details,
          maxLength: ReportReason.maxDetails,
          inputFormatters: const [TextLimit(ReportReason.maxDetails)],
          buildCounter: textLimitCounter(_details, ReportReason.maxDetails),
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: l10n.reportDetails,
            alignLabelWithHint: true,
          ),
        ),
        if (failure case final failure?) FailureText(failure),
        if (_reason == null)
          FilledButton(onPressed: null, child: Text(l10n.reportSend))
        else
          BusyButton(label: l10n.reportSend, busy: busy, onPressed: _send),
      ],
    );
  }
}

String reportReasonText(ReportReason reason, AppLocalizations l10n) =>
    switch (reason) {
      ReportReason.inappropriate => l10n.reportInappropriate,
      ReportReason.copyright => l10n.reportCopyright,
      ReportReason.misleading => l10n.reportMisleading,
      ReportReason.spam => l10n.reportSpam,
      ReportReason.creator => l10n.reportCreator,
      ReportReason.other => l10n.reportOther,
      ReportReason.ai => l10n.planTitle,
      ReportReason.review => l10n.reviewReported,
      ReportReason.profile => l10n.personReported,
    };
