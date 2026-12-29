import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'creator_providers.dart';

/// Typed answers in the user's courses. The creator marks each right or wrong.
class MarkingScreen extends ConsumerWidget {
  const MarkingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.markingTitle)),
      body: PagedListView(
        value: ref.watch(attemptsToMarkProvider),
        onRefresh: () => ref.refresh(attemptsToMarkProvider.future),
        onLoadMore: () => ref.read(attemptsToMarkProvider.notifier).loadMore(),
        empty: MessageView(icon: Icons.task_alt, message: l10n.markingEmpty),
        itemBuilder: (attempt) =>
            _AttemptCard(key: ValueKey(attempt.id), attempt: attempt),
      ),
    );
  }
}

class _AttemptCard extends ConsumerStatefulWidget {
  const _AttemptCard({required this.attempt, super.key});

  final AttemptToMark attempt;

  @override
  ConsumerState<_AttemptCard> createState() => _AttemptCardState();
}

class _AttemptCardState extends ConsumerState<_AttemptCard> with SubmitState {
  final _marks = <int, bool>{};

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await submit(
      () => ref
          .read(attemptsToMarkProvider.notifier)
          .mark(widget.attempt, _marks),
    );
    // Not in the card, which disappears with the answers.
    if (saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.markingSaved)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final attempt = widget.attempt;
    return Card(
      semanticContainer: false,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.md,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (attempt.lessonTitle.isEmpty)
                  Text(l10n.entranceTitle, style: theme.textTheme.titleLarge)
                else
                  CourseText(
                    attempt.lessonTitle,
                    isArabic: attempt.isArabic,
                    style: theme.textTheme.titleLarge,
                  ),
                CourseText(
                  attempt.courseTitle,
                  isArabic: attempt.isArabic,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            for (final answer in attempt.answers) ...[
              const Divider(height: 1),
              CourseText(
                answer.prompt,
                isArabic: attempt.isArabic,
                style: theme.textTheme.titleSmall,
              ),
              CourseText(answer.text, isArabic: attempt.isArabic),
              SegmentedButton<bool>(
                emptySelectionAllowed: true,
                segments: [
                  ButtonSegment(value: true, label: Text(l10n.quizRight)),
                  ButtonSegment(value: false, label: Text(l10n.quizWrong)),
                ],
                selected: {?_marks[answer.position]},
                onSelectionChanged: busy
                    ? null
                    : (selection) => setState(() {
                        if (selection.isEmpty) {
                          _marks.remove(answer.position);
                        } else {
                          _marks[answer.position] = selection.single;
                        }
                      }),
              ),
            ],
            if (failure case final failure?) FailureText(failure),
            BusyButton(
              label: l10n.markingSave,
              busy: busy,
              onPressed: _marks.length == attempt.answers.length ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}
