import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/managed_course.dart';
import 'creator_providers.dart';

/// Numbers and learners of one course, for its creator and admins.
class CourseStatsScreen extends ConsumerWidget {
  const CourseStatsScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.statsTitle)),
      body: PagedListView(
        header: _Numbers(courseId: courseId),
        isDivided: true,
        value: ref.watch(courseLearnersProvider(courseId)),
        onRefresh: () {
          ref
            ..invalidate(courseStatsProvider(courseId))
            ..invalidate(hardQuestionsProvider(courseId));
          return ref.refresh(courseLearnersProvider(courseId).future);
        },
        onLoadMore: () =>
            ref.read(courseLearnersProvider(courseId).notifier).loadMore(),
        empty: MessageView(
          icon: Icons.group_outlined,
          message: l10n.statsEmpty,
        ),
        itemBuilder: (learner) => _LearnerRow(learner: learner),
      ),
    );
  }
}

class _Numbers extends ConsumerWidget {
  const _Numbers({required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final value = ref.watch(courseStatsProvider(courseId));
    return Padding(
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.md,
        children: [
          Text(
            l10n.statsPrivacy,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          switch (value) {
            AsyncData(value: final stats) => Wrap(
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                _Number(label: l10n.statsLearners, value: stats.learners),
                _Number(label: l10n.statsGuests, value: stats.guests),
                _Number(
                  label: l10n.statsThisWeek,
                  value: stats.startedThisWeek,
                ),
                _Number(label: l10n.statsFinished, value: stats.finished),
                _Number(
                  label: l10n.statsCertificates,
                  value: stats.certificates,
                ),
                _Number(label: l10n.statsEntered, value: stats.entered),
              ],
            ),
            AsyncError(:final error) => ErrorView(
              error: error,
              // The list below failed too, most likely.
              onRetry: () => ref
                ..invalidate(courseStatsProvider(courseId))
                ..invalidate(courseLearnersProvider(courseId)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
          _HardQuestions(courseId: courseId),
          Semantics(
            header: true,
            child: Text(
              l10n.statsLearnerList,
              style: theme.textTheme.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Left out while it loads or fails, because the numbers above say so.
class _HardQuestions extends ConsumerWidget {
  const _HardQuestions({required this.courseId});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final questions = ref.watch(hardQuestionsProvider(courseId)).value;
    if (questions == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.statsHardest,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (questions.isEmpty)
          Text(l10n.statsHardestEmpty)
        else
          ListGroup(
            children: [
              for (final question in questions)
                ListTile(
                  title: Text(
                    question.prompt,
                    textDirection: _directionOf(question.prompt),
                  ),
                  subtitle: Text(
                    '${l10n.statsWrong(question.wrongPercent, question.learnerCount)}\n'
                    '${question.lessonTitle}',
                  ),
                ),
            ],
          ),
      ],
    );
  }

  static TextDirection _directionOf(String text) =>
      Bidi.detectRtlDirectionality(text)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

class _Number extends StatelessWidget {
  const _Number({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 140, maxWidth: 200),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value', style: theme.textTheme.headlineSmall),
                Text(label, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LearnerRow extends StatelessWidget {
  const _LearnerRow({required this.learner});

  final CourseLearner learner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: const Icon(Icons.person_outline),
      // Nicknames are written left to right in both languages.
      title: Text(learner.nickname, textDirection: TextDirection.ltr),
      subtitle: Text(
        [
          l10n.statsLearnerProgress(
            learner.completedCount,
            learner.lessonCount,
          ),
          if (learner.lateCount > 0) l10n.statsLate(learner.lateCount),
        ].join('\n'),
      ),
      trailing: learner.hasCertificate
          ? Tooltip(
              message: l10n.statsHasCertificate,
              child: Icon(
                Icons.workspace_premium,
                semanticLabel: l10n.statsHasCertificate,
              ),
            )
          : null,
    );
  }
}
