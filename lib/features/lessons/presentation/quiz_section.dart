import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../quizzes/domain/quiz.dart';
import '../../quizzes/presentation/quiz_controller.dart';

/// The quiz below the video. Shows nothing when the lesson has no quiz.
class QuizSection extends ConsumerWidget {
  const QuizSection({
    required this.lessonId,
    required this.isArabic,
    required this.progress,
    super.key,
  });

  final String lessonId;

  /// The language of the course.
  final bool isArabic;
  final LessonProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = quizControllerProvider(lessonId);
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
    final quiz = state.quiz;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Spacing.lg),
        const Divider(height: 1),
        const SizedBox(height: Spacing.lg),
        Semantics(
          header: true,
          child: Text(l10n.quizTitle, style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: Spacing.xs),
        Text(l10n.quizPassMark(quiz.passPercent)),
        if (quiz.isPassed && state.result == null) ...[
          const SizedBox(height: Spacing.sm),
          _Mark(isRight: true, label: l10n.quizPassedBefore),
        ],
        for (final (index, question) in quiz.questions.indexed) ...[
          const SizedBox(height: Spacing.md),
          _QuestionCard(
            question: question,
            number: index + 1,
            total: quiz.questions.length,
            isArabic: isArabic,
            choiceId: state.answers[question.id],
            isRight: state.result?.isRight[question.id],
            onChosen: state.canAnswer
                ? (choiceId) => controller.choose(question.id, choiceId)
                : null,
          ),
        ],
        const SizedBox(height: Spacing.lg),
        if (state.result case final result?)
          _ResultCard(result: result, onRetry: controller.restart)
        else ...[
          if (state.failure case final failure?) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                failureMessage(failure, l10n),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
            const SizedBox(height: Spacing.sm),
          ] else if (!state.hasAllAnswers) ...[
            Text(l10n.quizAnswerAll, style: theme.textTheme.bodySmall),
            const SizedBox(height: Spacing.sm),
          ],
          FilledButton(
            onPressed: state.canAnswer && state.hasAllAnswers
                ? () => controller.submit(progress)
                : null,
            child: state.isSubmitting
                ? SizedBox.square(
                    dimension: Spacing.lg,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: l10n.commonLoading,
                    ),
                  )
                : Text(l10n.quizSubmit),
          ),
        ],
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.number,
    required this.total,
    required this.isArabic,
    required this.choiceId,
    required this.isRight,
    required this.onChosen,
  });

  final Question question;
  final int number;
  final int total;
  final bool isArabic;
  final String? choiceId;

  /// Null until the quiz is graded.
  final bool? isRight;

  /// Null while the answers cannot be changed.
  final ValueChanged<String>? onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.quizQuestionNumber(number, total),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: Spacing.xs),
                  CourseText(
                    question.prompt,
                    isArabic: isArabic,
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Spacing.sm),
            RadioGroup<String>(
              groupValue: choiceId,
              onChanged: (value) {
                if (value != null) onChosen?.call(value);
              },
              child: Column(
                children: [
                  for (final choice in question.choices)
                    RadioListTile<String>(
                      value: choice.id,
                      enabled: onChosen != null,
                      // Graded answers stay readable, not greyed out.
                      fillColor: isRight == null
                          ? null
                          : WidgetStatePropertyAll(theme.colorScheme.onSurface),
                      title: CourseText(
                        choice.label,
                        isArabic: isArabic,
                        style: isRight == null
                            ? null
                            : TextStyle(color: theme.colorScheme.onSurface),
                      ),
                    ),
                ],
              ),
            ),
            if (isRight case final isRight?)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  Spacing.md,
                  Spacing.sm,
                  Spacing.md,
                  0,
                ),
                child: _Mark(
                  isRight: isRight,
                  label: isRight ? l10n.quizRight : l10n.quizWrong,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatefulWidget {
  const _ResultCard({required this.result, required this.onRetry});

  final QuizResult result;
  final VoidCallback onRetry;

  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard> {
  @override
  void initState() {
    super.initState();
    // The right and wrong marks push the result down, often off the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 300),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Read aloud when it appears.
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Mark(
                isRight: result.isPassed,
                label: result.isPassed ? l10n.quizPassed : l10n.quizNotPassed,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: Spacing.xs),
              Text(l10n.quizScore(result.scorePercent)),
              // The status under the video is usually off screen here.
              if (result.isPassed) ...[
                const SizedBox(height: Spacing.xs),
                Text(
                  result.isLessonCompleted
                      ? l10n.quizLessonComplete
                      : l10n.quizNowWatch,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.md),
        OutlinedButton(onPressed: widget.onRetry, child: Text(l10n.quizRetry)),
      ],
    );
  }
}

/// An icon and a word, so that color is never the only sign.
class _Mark extends StatelessWidget {
  const _Mark({required this.isRight, required this.label, this.style});

  final bool isRight;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = isRight ? colors.primary : colors.error;
    return Row(
      children: [
        Icon(isRight ? Icons.check_circle : Icons.cancel, color: color),
        const SizedBox(width: Spacing.sm),
        Expanded(
          child: Text(
            label,
            style: (style ?? const TextStyle()).copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
