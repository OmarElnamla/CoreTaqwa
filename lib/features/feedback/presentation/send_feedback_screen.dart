import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/feedback_repository.dart';
import '../domain/feedback.dart';

/// A message about the app to the admins.
class SendFeedbackScreen extends ConsumerStatefulWidget {
  const SendFeedbackScreen({super.key});

  @override
  ConsumerState<SendFeedbackScreen> createState() => _SendFeedbackScreenState();
}

class _SendFeedbackScreenState extends ConsumerState<SendFeedbackScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _body = TextEditingController();
  var _kind = FeedbackKind.problem;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).feedbackSent;
    final sent = await submit(
      () => ref.read(feedbackRepositoryProvider).send(_kind, _body.text),
    );
    if (!sent || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
    context.go(Routes.profile);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return UnsavedGuard(
      isDirty: _body.text.trim().isNotEmpty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.feedbackTitle,
          children: [
            Text(l10n.feedbackIntro),
            RadioGroup<FeedbackKind>(
              groupValue: _kind,
              onChanged: (value) => setState(() => _kind = value ?? _kind),
              child: Column(
                children: [
                  for (final kind in FeedbackKind.values)
                    RadioListTile<FeedbackKind>(
                      value: kind,
                      title: Text(feedbackKindText(kind, l10n)),
                      contentPadding: EdgeInsets.zero,
                    ),
                ],
              ),
            ),
            TextFormField(
              controller: _body,
              maxLength: AppFeedback.maxBody,
              inputFormatters: const [TextLimit(AppFeedback.maxBody)],
              buildCounter: textLimitCounter(_body, AppFeedback.maxBody),
              keyboardType: TextInputType.multiline,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: l10n.feedbackText,
                helperText: l10n.feedbackPrivate,
                helperMaxLines: 2,
                alignLabelWithHint: true,
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? l10n.feedbackMissing : null,
            ),
            if (failure case final failure?) FailureText(failure),
            BusyButton(label: l10n.feedbackSend, busy: busy, onPressed: _send),
          ],
        ),
      ),
    );
  }
}

String feedbackKindText(FeedbackKind kind, AppLocalizations l10n) =>
    switch (kind) {
      FeedbackKind.problem => l10n.feedbackProblem,
      FeedbackKind.idea => l10n.feedbackIdea,
      FeedbackKind.other => l10n.feedbackOther,
    };
