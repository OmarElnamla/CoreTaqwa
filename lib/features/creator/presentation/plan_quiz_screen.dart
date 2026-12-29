import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/form_page.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';
import 'quiz_text_screen.dart';

/// The drafted quiz of one lesson, with the answers. Questions can be removed
/// or written again from a text. Everything else is changed after saving.
class PlanQuizScreen extends StatefulWidget {
  const PlanQuizScreen({
    required this.lesson,
    required this.isArabic,
    required this.onChanged,
    super.key,
  });

  final PlanLesson lesson;
  final bool isArabic;
  final ValueChanged<PlanLesson> onChanged;

  @override
  State<PlanQuizScreen> createState() => _PlanQuizScreenState();
}

class _PlanQuizScreenState extends State<PlanQuizScreen> {
  late var _lesson = widget.lesson;

  void _change(PlanLesson lesson) {
    setState(() => _lesson = lesson);
    widget.onChanged(lesson);
  }

  Future<void> _writeFromText() async {
    final questions = await askForQuizText(
      context,
      title: _lesson.title,
      isArabic: widget.isArabic,
    );
    if (questions == null || !mounted) return;
    _change(_lesson.withQuiz(questions, isFromText: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final quiz = _lesson.quiz;
    return FormPage(
      title: l10n.quizTitle,
      children: [
        CourseText(
          _lesson.title,
          isArabic: widget.isArabic,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          quiz.isEmpty
              ? l10n.planQuizNone
              : _lesson.isQuizFromText
              ? l10n.planQuizFromText
              : l10n.planQuizWeak,
        ),
        for (final (index, question) in quiz.indexed)
          _DraftCard(
            question: question,
            number: index + 1,
            total: quiz.length,
            isArabic: widget.isArabic,
            onDelete: () => _change(
              _lesson.withQuiz(
                [...quiz]..removeAt(index),
                isFromText: _lesson.isQuizFromText,
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _writeFromText,
          icon: const Icon(Icons.notes),
          label: Text(l10n.quizTextTitle),
        ),
      ],
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.question,
    required this.number,
    required this.total,
    required this.isArabic,
    required this.onDelete,
  });

  final QuestionDraft question;
  final int number;
  final int total;
  final bool isArabic;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    // Learners see these two in the language of the course.
    final course = lookupAppLocalizations(Locale(isArabic ? 'ar' : 'en'));
    final choices = question.type == QuestionType.trueFalse
        ? [course.quizTrue, course.quizFalse]
        : question.choices;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.quizQuestionNumber(number, total))),
                IconButton(
                  onPressed: onDelete,
                  tooltip: l10n.commonDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            CourseText(
              question.prompt,
              isArabic: isArabic,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final (index, choice) in choices.indexed)
              MergeSemantics(
                child: Row(
                  spacing: Spacing.sm,
                  children: [
                    if (index == question.correct)
                      Icon(
                        Icons.check_circle,
                        color: colors.primary,
                        semanticLabel: l10n.planQuizRight,
                      )
                    else
                      Icon(Icons.circle_outlined, color: colors.outline),
                    Expanded(child: CourseText(choice, isArabic: isArabic)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
