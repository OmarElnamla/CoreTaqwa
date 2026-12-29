import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/user_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/feedback_repository.dart';
import '../domain/feedback.dart';
import 'send_feedback_screen.dart';

final openFeedbackProvider =
    AsyncNotifierProvider.autoDispose<OpenFeedback, PagedList<AppFeedback>>(
      OpenFeedback.new,
    );

class OpenFeedback extends PagedNotifier<AppFeedback> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<AppFeedback>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(feedbackRepositoryProvider)
      .fetchOpen(offset: offset, limit: limit);

  @override
  String idOf(AppFeedback item) => item.id;

  Future<void> finish(String id) async {
    await ref.read(feedbackRepositoryProvider).finish(id);
    if (ref.mounted) ref.invalidateSelf();
  }
}

/// What people wrote about the app. Only for admins.
class FeedbackInboxScreen extends ConsumerWidget {
  const FeedbackInboxScreen({super.key});

  Future<void> _finish(BuildContext context, WidgetRef ref, String id) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(openFeedbackProvider.notifier).finish(id);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.feedbackInbox)),
      body: PagedListView(
        value: ref.watch(openFeedbackProvider),
        onRefresh: () => ref.refresh(openFeedbackProvider.future),
        onLoadMore: () => ref.read(openFeedbackProvider.notifier).loadMore(),
        empty: MessageView(icon: Icons.task_alt, message: l10n.feedbackEmpty),
        itemBuilder: (item) => Card(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.sm,
              children: [
                Wrap(
                  spacing: Spacing.sm,
                  runSpacing: Spacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Tag(
                      icon: switch (item.kind) {
                        FeedbackKind.problem => Icons.bug_report_outlined,
                        FeedbackKind.idea => Icons.lightbulb_outline,
                        FeedbackKind.other => Icons.chat_bubble_outline,
                      },
                      label: feedbackKindText(item.kind, l10n),
                    ),
                    Text(DateFormat.yMMMd(locale).format(item.sentAt)),
                  ],
                ),
                UserText(item.body),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => _finish(context, ref, item.id),
                    child: Text(l10n.feedbackDone),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
