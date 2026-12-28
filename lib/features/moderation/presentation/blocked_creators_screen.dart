import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/moderation.dart';
import 'moderation_providers.dart';

class BlockedCreatorsScreen extends ConsumerWidget {
  const BlockedCreatorsScreen({super.key});

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    BlockedCreator creator,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await ref.read(blockedCreatorsProvider.notifier).unblock(creator.id);
      message = l10n.blockUndone(creator.nickname);
    } catch (error) {
      message = failureMessage(asFailure(error), l10n);
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.blockedTitle)),
      body: PagedListView(
        value: ref.watch(blockedCreatorsProvider),
        onRefresh: () => ref.refresh(blockedCreatorsProvider.future),
        onLoadMore: () => ref.read(blockedCreatorsProvider.notifier).loadMore(),
        empty: MessageView(
          icon: Icons.person_off_outlined,
          message: l10n.blockedEmpty,
        ),
        itemBuilder: (creator) => Card(
          child: ListTile(
            title: Text(creator.nickname),
            trailing: TextButton(
              onPressed: () => _unblock(context, ref, creator),
              child: Text(l10n.blockUndo),
            ),
          ),
        ),
      ),
    );
  }
}
