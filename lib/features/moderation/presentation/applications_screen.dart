import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/links/links.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/moderation.dart';
import 'moderation_providers.dart';

/// People who want to make courses, the oldest application first.
class ApplicationsScreen extends ConsumerWidget {
  const ApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.applicationsTitle)),
      body: PagedListView(
        value: ref.watch(applicationsProvider),
        onRefresh: () => ref.refresh(applicationsProvider.future),
        onLoadMore: () => ref.read(applicationsProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.task_alt,
          message: l10n.applicationsEmpty,
        ),
        itemBuilder: (pending) => _ApplicationCard(
          key: ValueKey(pending.application.userId),
          pending: pending,
        ),
      ),
    );
  }
}

class _ApplicationCard extends ConsumerStatefulWidget {
  const _ApplicationCard({required this.pending, super.key});

  final PendingApplication pending;

  @override
  ConsumerState<_ApplicationCard> createState() => _ApplicationCardState();
}

class _ApplicationCardState extends ConsumerState<_ApplicationCard>
    with SubmitState {
  /// Kept when sending fails, so that it need not be typed again.
  var _reason = '';

  Future<void> _decide({String? refusal}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nickname = widget.pending.nickname;
    var message = refusal == null
        ? l10n.applicationApproved(nickname)
        : l10n.applicationRefused;
    await submit(() async {
      try {
        await ref
            .read(applicationsProvider.notifier)
            .decide(widget.pending.application, refusal: refusal);
      } catch (error) {
        message = failureMessage(asFailure(error), l10n);
      }
    });
    // Not in the card, which disappears with the application.
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refuse() async {
    final l10n = AppLocalizations.of(context);
    final reason = await showTextPrompt(
      context,
      title: l10n.reviewReject,
      label: l10n.applicationReason,
      confirm: l10n.reviewReject,
      maxLength: maxDecisionReason,
      maxLines: 6,
      initial: _reason,
    );
    if (reason == null || !mounted) return;
    _reason = reason;
    await _decide(refusal: reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final answers = widget.pending.application.answers;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            Text(widget.pending.nickname, style: theme.textTheme.titleLarge),
            _Answer(label: l10n.applicationName, text: answers.fullName),
            _Answer(label: l10n.applicationSubject, text: answers.subject),
            _Answer(
              label: l10n.applicationMotivation,
              text: answers.motivation,
            ),
            if (answers.link case final link?)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => openLink(context, ref, Uri.parse(link)),
                  icon: const Icon(Icons.open_in_new),
                  // The whole address, so that nothing is hidden in it.
                  label: Text(link, textDirection: TextDirection.ltr),
                ),
              ),
            BusyButton(
              label: l10n.reviewApprove,
              busy: busy,
              onPressed: _decide,
            ),
            OutlinedButton(
              onPressed: busy ? null : _refuse,
              child: Text(l10n.reviewReject),
            ),
          ],
        ),
      ),
    );
  }
}

class _Answer extends StatelessWidget {
  const _Answer({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(text),
      ],
    );
  }
}
