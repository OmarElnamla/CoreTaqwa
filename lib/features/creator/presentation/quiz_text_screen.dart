import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/course_plan_repository.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';

/// Opens [QuizTextScreen]. Null means that the creator went back.
Future<List<QuestionDraft>?> askForQuizText(
  BuildContext context, {
  required String title,
  required bool isArabic,
}) => Navigator.push(
  context,
  MaterialPageRoute<List<QuestionDraft>>(
    builder: (_) => QuizTextScreen(title: title, isArabic: isArabic),
  ),
);

/// The creator pastes the transcript or notes of a lesson, and the AI drafts
/// questions from it. Closes with the questions.
class QuizTextScreen extends ConsumerStatefulWidget {
  const QuizTextScreen({
    required this.title,
    required this.isArabic,
    super.key,
  });

  /// The title of the lesson.
  final String title;

  /// The language of the course.
  final bool isArabic;

  @override
  ConsumerState<QuizTextScreen> createState() => _QuizTextScreenState();
}

class _QuizTextScreenState extends ConsumerState<QuizTextScreen>
    with SubmitState {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  var _foundNothing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _write() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _foundNothing = false);
    var questions = const <QuestionDraft>[];
    final done = await submit(
      () async => questions = await ref
          .read(coursePlanRepositoryProvider)
          .draftQuizFromText(
            title: widget.title,
            text: _text.text,
            isArabic: widget.isArabic,
          ),
    );
    if (!done || !mounted) return;
    if (questions.isEmpty) {
      setState(() => _foundNothing = true);
    } else {
      Navigator.pop(context, questions);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return UnsavedGuard(
      isDirty: _text.text.trim().isNotEmpty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.quizTextTitle,
          children: [
            Text(l10n.quizTextIntro),
            Text(l10n.quizTextHow),
            TextFormField(
              controller: _text,
              enabled: !busy,
              maxLength: CoursePlan.maxQuizText,
              inputFormatters: const [TextLimit(CoursePlan.maxQuizText)],
              buildCounter: textLimitCounter(_text, CoursePlan.maxQuizText),
              keyboardType: TextInputType.multiline,
              minLines: 6,
              maxLines: 12,
              decoration: InputDecoration(
                labelText: l10n.quizTextLabel,
                errorMaxLines: 3,
                alignLabelWithHint: true,
              ),
              validator: (value) =>
                  (value ?? '').trim().runes.length < CoursePlan.minQuizText
                  ? l10n.quizTextShort(CoursePlan.minQuizText)
                  : null,
            ),
            Text(
              l10n.quizTextNotice,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_foundNothing)
              Semantics(liveRegion: true, child: Text(l10n.quizTextNothing)),
            if (failure case final failure?) FailureText(failure),
            BusyButton(
              label: l10n.quizTextStart,
              busy: busy,
              onPressed: _write,
            ),
            if (busy)
              Semantics(liveRegion: true, child: Text(l10n.planWaiting)),
          ],
        ),
      ),
    );
  }
}
