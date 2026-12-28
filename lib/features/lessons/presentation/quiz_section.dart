import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../quizzes/domain/quiz.dart';
import '../../quizzes/presentation/quiz_controller.dart';

/// A quiz, one question at a time, and then its result. Shows nothing when the
/// lesson has no quiz.
class QuizSection extends ConsumerStatefulWidget {
  const QuizSection({
    required this.lessonId,
    required this.isArabic,
    required this.progress,
    required this.hasVideo,
    super.key,
  });

  final String lessonId;

  /// The language of the course.
  final bool isArabic;
  final LessonProgress progress;

  /// False for a separate quiz.
  final bool hasVideo;

  @override
  ConsumerState<QuizSection> createState() => _QuizSectionState();
}

class _QuizSectionState extends ConsumerState<QuizSection> {
  /// The next question or the result can be shorter or longer than what was
  /// there, so its beginning is brought into view.
  void _showTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 250),
    );
  });

  @override
  Widget build(BuildContext context) {
    final provider = quizControllerProvider(widget.lessonId);
    ref.listen(provider, (before, after) {
      if (before?.value?.result == null && after.value?.result != null) {
        _showTop();
      }
    });
    final value = ref.watch(provider);
    if (!value.hasValue) {
      return Padding(
        padding: const EdgeInsets.only(top: Spacing.lg),
        child: value.hasError && !value.isLoading
            ? ErrorView(
                error: value.error!,
                onRetry: () => ref.invalidate(provider),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final state = value.value;
    if (state == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = ref.read(provider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.hasVideo) ...[
          const SizedBox(height: Spacing.lg),
          const Divider(height: 1),
          const SizedBox(height: Spacing.lg),
          Semantics(
            header: true,
            child: Text(l10n.quizTitle, style: theme.textTheme.titleLarge),
          ),
          const SizedBox(height: Spacing.sm),
        ],
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            Tag(
              icon: Icons.flag_outlined,
              label: l10n.quizPassMark(state.quiz.passPercent),
            ),
            if (state.quiz.isPassed && state.result == null)
              Tag(
                icon: Icons.check_circle,
                tone: TagTone.primary,
                label: l10n.quizPassedBefore,
              ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        if (state.result case final result?)
          _Result(
            state: state,
            result: result,
            isArabic: widget.isArabic,
            hasVideo: widget.hasVideo,
            onRetry: () {
              controller.restart();
              _showTop();
            },
          )
        else
          _QuestionStep(
            state: state,
            isArabic: widget.isArabic,
            onChosen: (choiceId) =>
                controller.choose(state.question.id, choiceId),
            onMove: (index) {
              controller.goTo(index);
              _showTop();
            },
            onSubmit: () => controller.submit(widget.progress),
          ),
      ],
    );
  }
}

class _QuestionStep extends StatelessWidget {
  const _QuestionStep({
    required this.state,
    required this.isArabic,
    required this.onChosen,
    required this.onMove,
    required this.onSubmit,
  });

  final QuizState state;
  final bool isArabic;
  final ValueChanged<String> onChosen;
  final ValueChanged<int> onMove;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final question = state.question;
    final total = state.quiz.questions.length;
    final chosen = state.answers[question.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: LinearProgressIndicator(value: (state.index + 1) / total),
        ),
        const SizedBox(height: Spacing.md),
        // Read aloud when the next question appears.
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.xs,
            children: [
              Text(
                l10n.quizQuestionNumber(state.index + 1, total),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              CourseText(
                question.prompt,
                isArabic: isArabic,
                style: theme.textTheme.titleLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        RadioGroup<String>(
          groupValue: chosen,
          onChanged: (value) {
            if (value != null) onChosen(value);
          },
          child: Column(
            spacing: Spacing.sm,
            children: [
              for (final choice in question.choices)
                _ChoiceCard(
                  choice: choice,
                  isArabic: isArabic,
                  isChosen: choice.id == chosen,
                  enabled: state.canAnswer,
                ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.lg),
        if (state.failure case final failure?) ...[
          FailureText(failure),
          const SizedBox(height: Spacing.md),
        ] else if (chosen == null) ...[
          Text(l10n.quizChoose, style: theme.textTheme.bodySmall),
          const SizedBox(height: Spacing.sm),
        ],
        Row(
          spacing: Spacing.sm,
          children: [
            if (state.index > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: state.canAnswer
                      ? () => onMove(state.index - 1)
                      : null,
                  child: Text(l10n.commonPrevious, textAlign: TextAlign.center),
                ),
              ),
            Expanded(
              child: state.isLastQuestion
                  ? FilledButton(
                      onPressed: state.canAnswer && state.hasAllAnswers
                          ? onSubmit
                          : null,
                      child: state.isSubmitting
                          ? SizedBox.square(
                              dimension: Spacing.lg,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: l10n.commonLoading,
                              ),
                            )
                          : Text(l10n.quizSubmit, textAlign: TextAlign.center),
                    )
                  : FilledButton(
                      onPressed: chosen == null
                          ? null
                          : () => onMove(state.index + 1),
                      child: Text(l10n.commonNext, textAlign: TextAlign.center),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One answer as a large card. The whole card can be tapped.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.choice,
    required this.isArabic,
    required this.isChosen,
    required this.enabled,
  });

  final AnswerChoice choice;
  final bool isArabic;
  final bool isChosen;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      color: isChosen ? colors.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.md,
        side: BorderSide(
          color: isChosen ? colors.primary : colors.outlineVariant,
          width: 2,
        ),
      ),
      child: RadioListTile<String>(
        value: choice.id,
        enabled: enabled,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Spacing.sm,
          vertical: Spacing.xs,
        ),
        title: CourseText(
          choice.label,
          isArabic: isArabic,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: isChosen ? colors.onPrimaryContainer : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// The score, what it means, and every question with the given answer. The
/// server does not tell which answer would have been right.
class _Result extends StatelessWidget {
  const _Result({
    required this.state,
    required this.result,
    required this.isArabic,
    required this.hasVideo,
    required this.onRetry,
  });

  final QuizState state;
  final QuizResult result;
  final bool isArabic;
  final bool hasVideo;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.md,
              children: [
                // Read aloud when it appears.
                Semantics(
                  liveRegion: true,
                  child: Column(
                    spacing: Spacing.sm,
                    children: [
                      _ScoreRing(result: result),
                      Text(
                        result.isPassed ? l10n.quizPassed : l10n.quizNotPassed,
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        l10n.quizScore(result.scorePercent),
                        textAlign: TextAlign.center,
                      ),
                      if (result.isPassed && hasVideo)
                        Text(
                          result.isLessonCompleted
                              ? l10n.quizLessonComplete
                              : l10n.quizNowWatch,
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
                OutlinedButton(onPressed: onRetry, child: Text(l10n.quizRetry)),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.lg),
        Semantics(
          header: true,
          child: Text(l10n.quizYourAnswers, style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: Spacing.sm),
        ListGroup(
          children: [
            for (final question in state.quiz.questions)
              _AnswerRow(
                question: question,
                choiceId: state.answers[question.id],
                isRight: result.isRight[question.id] ?? false,
                isArabic: isArabic,
              ),
          ],
        ),
      ],
    );
  }
}

/// The share of right answers as a circle around an icon.
class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.result});

  final QuizResult result;

  static const _size = 96.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = result.isPassed ? colors.primary : colors.tertiary;
    // The words below say the same.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: Stack(
          fit: StackFit.expand,
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: result.scorePercent / 100,
              strokeWidth: Spacing.sm,
              color: color,
              backgroundColor: colors.surfaceContainerHighest,
            ),
            Icon(
              result.isPassed ? Icons.emoji_events : Icons.replay,
              size: Sizes.icon,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.question,
    required this.choiceId,
    required this.isRight,
    required this.isArabic,
  });

  final Question question;
  final String? choiceId;
  final bool isRight;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = isRight ? theme.colorScheme.primary : theme.colorScheme.error;
    final answer = question.choices
        .where((choice) => choice.id == choiceId)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.xs,
        children: [
          CourseText(
            question.prompt,
            isArabic: isArabic,
            style: theme.textTheme.titleSmall,
          ),
          if (answer != null) CourseText(answer.label, isArabic: isArabic),
          // An icon and a word, so that color is never the only sign.
          Row(
            spacing: Spacing.sm,
            children: [
              Icon(isRight ? Icons.check_circle : Icons.cancel, color: color),
              Expanded(
                child: Text(
                  isRight ? l10n.quizRight : l10n.quizWrong,
                  style: TextStyle(color: color),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
