import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/help_repository.dart';

/// Ready answers first, which also work offline. Then the AI assistant.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

typedef _Reply = ({String question, String? answer});

class _HelpScreenState extends ConsumerState<HelpScreen> with SubmitState {
  static const _maxReportText = 1000;

  final _form = GlobalKey<FormState>();
  final _question = TextEditingController();
  _Reply? _reply;
  var _reported = false;

  /// Kept when sending a report fails.
  var _reportText = '';

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final question = _question.text.trim();
    setState(() => _reply = null);
    await submit(() async {
      final answer = await ref.read(helpRepositoryProvider).ask(question);
      if (!mounted) return;
      setState(() {
        _reply = (question: question, answer: answer);
        _reported = false;
      });
    });
  }

  Future<void> _report(String question, String answer) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = await showTextPrompt(
      context,
      title: l10n.helpReport,
      label: l10n.planReportWhat,
      confirm: l10n.reportSend,
      maxLength: _maxReportText,
      maxLines: 6,
      initial: _reportText,
    );
    if (text == null || !mounted) return;
    _reportText = text;
    final sent = await submit(
      () => ref
          .read(helpRepositoryProvider)
          .report(question: question, answer: answer, details: text),
    );
    if (!sent) return;
    _reportText = '';
    setState(() => _reported = true);
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
  }

  String? _validate(String? value) => (value ?? '').trim().runes.length < 3
      ? AppLocalizations.of(context).helpQuestionTooShort
      : null;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Form(
      key: _form,
      child: FormPage(
        title: l10n.helpTitle,
        children: [
          _Heading(l10n.helpCommon),
          ListGroup(
            children: [
              for (final (question, answer) in [
                (l10n.helpCodeQuestion, l10n.helpCodeAnswer),
                (l10n.helpPasswordQuestion, l10n.helpPasswordAnswer),
                (l10n.helpProgressQuestion, l10n.helpProgressAnswer),
                (l10n.helpVideoQuestion, l10n.helpVideoAnswer),
                (l10n.helpLockedQuestion, l10n.helpLockedAnswer),
                (l10n.helpCertificateQuestion, l10n.helpCertificateAnswer),
                (l10n.helpTeachQuestion, l10n.helpTeachAnswer),
              ])
                ExpansionTile(
                  title: Text(question),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                    Spacing.md,
                    0,
                    Spacing.md,
                    Spacing.md,
                  ),
                  children: [Text(answer)],
                ),
            ],
          ),
          _Heading(l10n.helpAskTitle),
          Text(l10n.helpAskIntro),
          TextFormField(
            controller: _question,
            enabled: !busy,
            minLines: 2,
            maxLines: 5,
            maxLength: HelpRepository.maxQuestion,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l10n.helpQuestion,
              alignLabelWithHint: true,
            ),
            validator: _validate,
          ),
          Text(l10n.helpNotice, style: theme.textTheme.bodySmall),
          if (failure case final failure?) FailureText(failure),
          BusyButton(label: l10n.helpAsk, busy: busy, onPressed: _ask),
          if (_reply case (:final question, :final answer)) ...[
            Semantics(
              liveRegion: true,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Spacing.sm,
                    children: [
                      Text(
                        answer == null ? l10n.helpUnknown : l10n.helpAnswer,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (answer != null) ...[
                        // The answer uses the language of the question.
                        Directionality(
                          textDirection: _directionOf(answer),
                          child: SelectableText(answer),
                        ),
                        Text(
                          l10n.helpAnswerNote,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            if (answer != null && !_reported)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy ? null : () => _report(question, answer),
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(l10n.helpReport),
                ),
              ),
          ],
          _Heading(l10n.helpContactTitle),
          Text(l10n.helpContact),
          SelectableText(
            Env.supportEmail.isEmpty
                ? Env.missingSupportEmail
                : Env.supportEmail,
            textDirection: TextDirection.ltr,
          ),
        ],
      ),
    );
  }
}

final _arabic = RegExp(r'[\u0600-\u06FF]');

/// Button names of the other language can be inside, so the start decides.
TextDirection _directionOf(String text) {
  final start = text.length > 60 ? text.substring(0, 60) : text;
  return _arabic.allMatches(start).length * 2 > start.length
      ? TextDirection.rtl
      : TextDirection.ltr;
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
