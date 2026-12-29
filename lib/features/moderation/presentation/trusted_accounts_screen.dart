import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../profile/domain/nickname.dart';
import '../domain/moderation.dart';
import 'moderation_providers.dart';

/// People whose courses go live without a review. Only for admins.
class TrustedAccountsScreen extends ConsumerStatefulWidget {
  const TrustedAccountsScreen({super.key});

  @override
  ConsumerState<TrustedAccountsScreen> createState() =>
      _TrustedAccountsScreenState();
}

class _TrustedAccountsScreenState extends ConsumerState<TrustedAccountsScreen> {
  /// Typed for an account that could not be added.
  var _unsaved = '';

  Future<bool> _change(Future<void> Function() change, String done) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await change();
      messenger.showSnackBar(SnackBar(content: Text(done)));
      return true;
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
      return false;
    }
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final text = await showTextPrompt(
      context,
      title: l10n.trustedAdd,
      label: l10n.nicknameTitle,
      confirm: l10n.trustedGive,
      maxLength: Nickname.maxLength,
      initial: _unsaved,
    );
    if (text == null || !mounted) return;
    final nickname = text.trim();
    _unsaved = nickname;
    final added = await _change(
      () => ref.read(trustedAccountsProvider.notifier).add(nickname),
      l10n.trustedAdded(nickname),
    );
    if (added) _unsaved = '';
  }

  Future<void> _remove(TrustedAccount account) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.trustedRemoveTitle(account.nickname),
      body: l10n.trustedRemoveBody,
      confirm: l10n.trustedRemove,
    );
    if (!confirmed || !mounted) return;
    await _change(
      () => ref.read(trustedAccountsProvider.notifier).remove(account.id),
      l10n.trustedRemoved(account.nickname),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trustedTitle)),
      body: PagedListView(
        value: ref.watch(trustedAccountsProvider),
        onRefresh: () => ref.refresh(trustedAccountsProvider.future),
        onLoadMore: () => ref.read(trustedAccountsProvider.notifier).loadMore(),
        header: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.md,
            children: [
              Text(l10n.trustedHelp),
              // Not at the bottom, where messages would cover it.
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: Text(l10n.trustedAdd),
              ),
            ],
          ),
        ),
        empty: MessageView(
          icon: Icons.verified_outlined,
          message: l10n.trustedEmpty,
        ),
        itemBuilder: (account) => Card(
          child: ListTile(
            title: Text(account.nickname),
            trailing: TextButton(
              onPressed: () => _remove(account),
              child: Text(l10n.trustedRemove),
            ),
          ),
        ),
      ),
    );
  }
}
