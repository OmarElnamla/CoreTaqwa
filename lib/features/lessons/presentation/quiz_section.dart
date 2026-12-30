import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../../quizzes/domain/quiz.dart';
import '../../quizzes/presentation/quiz_controller.dart';

/// A quiz, one question at a time, and then its result. Shows nothing when the
/// lesson has no quiz.
class QuizSection extends ConsumerStatefulWidget {
  const QuizSection({
    required this.courseId,
    required this.lessonId,
    required this.isArabic,
    required this.progress,
    required this.hasVideo,
    this.isBook = false,
    super.key,
  });

  final String lessonId;

  /// The language of the course.
  final bool isArabic;
  final LessonProgress progress;

  /// False for a separate quiz.
  final bool hasVideo;

  /// The quiz is below a book.
  final bool isBook;

  /// Loaded again after passing, because more of it may appear.
  final String courseId;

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

  /// Asks first when the answers can be sent only once.
  Future<void> _submit(QuizState state) async {
    final l10n = AppLocalizations.of(context);
    if (state.quiz.isSingleAttempt &&
        !await showConfirmation(
          context,
          title: l10n.quizSingleConfirmTitle,
          body: l10n.quizSingleConfirmBody,
          confirm: l10n.quizSubmit,
        )) {
      return;
    }
    if (!mounted) return;
    await ref
        .read(quizControllerProvider(widget.lessonId).notifier)
        .submit(widget.progress);
  }

  @override
  Widget build(BuildContext context) {
    final provider = quizControllerProvider(widget.lessonId);
    ref.listen(provider, (before, after) {
      bool isDone(AsyncValue<QuizState?>? value) =>
          value?.value?.result != null || value?.value?.attempt != null;
      if (before?.value != null && !isDone(before) && isDone(after)) {
        unawaited(HapticFeedback.mediumImpact());
        _showTop();
      }
      final isPassed = after.value?.result?.isPassed ?? false;
      if (isPassed && !(before?.value?.result?.isPassed ?? false)) {
        ref.invalidate(courseProvider(widget.courseId));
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
        if (widget.hasVideo || widget.isBook) ...[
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
            if (state.quiz.isSingleAttempt)
              Tag(
                icon: Icons.looks_one_outlined,
                tone: TagTone.time,
                label: l10n.quizSingleAttempt,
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
        if (state.attempt case final attempt?)
          _TypedAttemptView(
            attempt: attempt,
            canRetry: state.canRetry,
            isArabic: widget.isArabic,
            onCheck: () {
              ref.invalidate(provider);
              // More may open after the creator accepted the answers.
              ref.invalidate(courseProvider(widget.courseId));
            },
            onRetry: () {
              controller.restart();
              _showTop();
            },
          )
        else if (state.result case final result?)
          _Result(
            state: state,
            result: result,
            isArabic: widget.isArabic,
            hasVideo: widget.hasVideo,
            isBook: widget.isBook,
            onRetry: () {
              controller.restart();
              _showTop();
            },
          )
        else
          _QuestionStep(
            state: state,
            isArabic: widget.isArabic,
            onAnswered: (answer) =>
                controller.answer(state.question.id, answer),
            onMove: (index) {
              controller.goTo(index);
              _showTop();
            },
            onSubmit: () => _submit(state),
          ),
      ],
    );
  }
}

class _QuestionStep extends StatelessWidget {
  const _QuestionStep({
    required this.state,
    required this.isArabic,
    required this.onAnswered,
    required this.onMove,
    required this.onSubmit,
  });

  final QuizState state;
  final bool isArabic;
  final ValueChanged<String> onAnswered;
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
        // The question on a quiet panel, with how far the learner is.
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: Radii.lg,
          ),
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Spacing.md,
              children: [
                ExcludeSemantics(
                  child: TweenAnimationBuilder(
                    tween: Tween<double>(end: (state.index + 1) / total),
                    duration: Motion.quick(context),
                    builder: (_, value, _) =>
                        LinearProgressIndicator(value: value),
                  ),
                ),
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
                          color: theme.colorScheme.onSurfaceVariant,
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
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        if (question.isTyped)
          _TypedAnswerField(
            key: ValueKey(question.id),
            initial: chosen ?? '',
            isArabic: isArabic,
            enabled: state.canAnswer,
            onChanged: onAnswered,
          ),
        RadioGroup<String>(
          groupValue: chosen,
          onChanged: (value) {
            if (value == null) return;
            // A light tick under the finger.
            unawaited(HapticFeedback.selectionClick());
            onAnswered(value);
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
          Text(
            question.isTyped ? l10n.quizType : l10n.quizChoose,
            style: theme.textTheme.bodySmall,
          ),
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

/// Where the learner types an answer. What was typed is kept by the quiz.
class _TypedAnswerField extends StatefulWidget {
  const _TypedAnswerField({
    required this.initial,
    required this.isArabic,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final String initial;
  final bool isArabic;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_TypedAnswerField> createState() => _TypedAnswerFieldState();
}

class _TypedAnswerFieldState extends State<_TypedAnswerField> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: _text,
      enabled: widget.enabled,
      onChanged: widget.onChanged,
      textDirection: widget.isArabic ? TextDirection.rtl : TextDirection.ltr,
      minLines: 3,
      maxLines: 8,
      maxLength: Question.maxTypedAnswer,
      inputFormatters: const [TextLimit(Question.maxTypedAnswer)],
      buildCounter: textLimitCounter(_text, Question.maxTypedAnswer),
      decoration: InputDecoration(
        labelText: l10n.quizTypedAnswer,
        helperText: l10n.quizTypedHelp,
        helperMaxLines: 3,
        alignLabelWithHint: true,
      ),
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

  static const _minHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return AnimatedContainer(
      duration: Motion.quick(context),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isChosen
            ? colors.primaryContainer
            : colors.surfaceContainerLowest,
        borderRadius: Radii.md,
      ),
      // In front, so that a thicker border does not push the text.
      foregroundDecoration: BoxDecoration(
        borderRadius: Radii.md,
        border: isChosen
            ? Border.all(color: colors.primary, width: 2)
            : Border.all(color: colors.outline),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: RadioListTile<String>(
          value: choice.id,
          enabled: enabled,
          minTileHeight: _minHeight,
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
    required this.isBook,
    required this.onRetry,
  });

  final QuizState state;
  final QuizResult result;
  final bool isArabic;
  final bool hasVideo;
  final bool isBook;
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
                      _ScoreRing(
                        scorePercent: result.scorePercent,
                        isPassed: result.isPassed,
                        canRetry: state.canRetry,
                      ),
                      Text(
                        result.isPassed ? l10n.quizPassed : l10n.quizNotPassed,
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        l10n.quizScore(result.scorePercent),
                        textAlign: TextAlign.center,
                      ),
                      if (result.isPassed && (hasVideo || isBook))
                        Text(
                          result.isLessonCompleted
                              ? l10n.quizLessonComplete
                              : isBook
                              ? l10n.quizNowRead
                              : l10n.quizNowWatch,
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ),
                ),
                if (state.canRetry)
                  OutlinedButton(
                    onPressed: onRetry,
                    child: Text(l10n.quizRetry),
                  )
                else
                  Text(l10n.quizAttemptUsed, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        // An entrance exam gives only the score.
        if (result.isRight.isNotEmpty) ...[
          const SizedBox(height: Spacing.lg),
          _Answers(
            answers: [
              for (final question in state.quiz.questions)
                GivenAnswer(
                  prompt: question.prompt,
                  text: question.textOf(state.answers[question.id]) ?? '',
                  isRight: result.isRight[question.id] ?? false,
                ),
            ],
            isArabic: isArabic,
          ),
        ],
      ],
    );
  }
}

/// An earlier attempt: waiting for the creator, or with a score.
class _TypedAttemptView extends StatelessWidget {
  const _TypedAttemptView({
    required this.attempt,
    required this.canRetry,
    required this.isArabic,
    required this.onCheck,
    required this.onRetry,
  });

  final TypedAttempt attempt;
  final bool canRetry;
  final bool isArabic;
  final VoidCallback onCheck;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final score = attempt.scorePercent;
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
                Semantics(
                  liveRegion: true,
                  child: Column(
                    spacing: Spacing.sm,
                    children: [
                      if (score == null)
                        const IconBadge(Icons.hourglass_empty)
                      else
                        _ScoreRing(
                          scorePercent: score,
                          isPassed: attempt.isPassed,
                          canRetry: canRetry,
                        ),
                      Text(
                        score == null
                            ? l10n.quizWaitingTitle
                            : attempt.isPassed
                            ? l10n.quizPassed
                            : l10n.quizNotPassed,
                        style: theme.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        score == null
                            ? l10n.quizWaitingBody
                            : l10n.quizScore(score),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                if (score == null || canRetry)
                  OutlinedButton(
                    onPressed: score == null ? onCheck : onRetry,
                    child: Text(
                      score == null ? l10n.applyCheck : l10n.quizRetry,
                    ),
                  )
                else
                  Text(l10n.quizAttemptUsed, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        if (attempt.answers.isNotEmpty) ...[
          const SizedBox(height: Spacing.lg),
          _Answers(answers: attempt.answers, isArabic: isArabic),
        ],
      ],
    );
  }
}

class _Answers extends StatelessWidget {
  const _Answers({required this.answers, required this.isArabic});

  final List<GivenAnswer> answers;
  final bool isArabic;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.sm,
    children: [
      Semantics(
        header: true,
        child: Text(
          AppLocalizations.of(context).quizYourAnswers,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      ListGroup(
        children: [
          for (final answer in answers)
            _AnswerRow(answer: answer, isArabic: isArabic),
        ],
      ),
    ],
  );
}

/// The share of right answers as a circle around an icon.
class _ScoreRing extends StatelessWidget {
  const _ScoreRing({
    required this.scorePercent,
    required this.isPassed,
    required this.canRetry,
  });

  final int scorePercent;
  final bool isPassed;
  final bool canRetry;

  static const _size = 96.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = isPassed ? colors.primary : colors.tertiary;
    // The words below say the same.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: _size,
        child: Stack(
          fit: StackFit.expand,
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: scorePercent / 100,
              strokeWidth: Spacing.sm,
              color: color,
              backgroundColor: colors.surfaceContainerHighest,
            ),
            Icon(
              isPassed
                  ? Icons.emoji_events
                  : canRetry
                  ? Icons.replay
                  : Icons.close,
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
  const _AnswerRow({required this.answer, required this.isArabic});

  final GivenAnswer answer;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (icon, color, word) = switch (answer.isRight) {
      true => (Icons.check_circle, colors.primary, l10n.quizRight),
      false => (Icons.cancel, colors.error, l10n.quizWrong),
      null => (
        Icons.hourglass_empty,
        colors.onSurfaceVariant,
        l10n.quizUnmarked,
      ),
    };
    return Padding(
      padding: const EdgeInsets.all(Spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.xs,
        children: [
          CourseText(
            answer.prompt,
            isArabic: isArabic,
            style: theme.textTheme.titleSmall,
          ),
          if (answer.text.isNotEmpty)
            CourseText(answer.text, isArabic: isArabic),
          // An icon and a word, so that color is never the only sign.
          Row(
            spacing: Spacing.sm,
            children: [
              Icon(icon, color: color),
              Expanded(
                child: Text(word, style: TextStyle(color: color)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
