import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/creator_repository.dart';
import '../domain/managed_course.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';
import 'drag_to_order.dart';
import 'quiz_text_screen.dart';

/// The questions of one lesson, saved all together.
class QuizEditorScreen extends StatelessWidget {
  const QuizEditorScreen({
    required this.courseId,
    required this.lessonId,
    super.key,
  });

  final String courseId;
  final String lessonId;

  @override
  Widget build(BuildContext context) => EditableCourseLoader(
    courseId: courseId,
    title: AppLocalizations.of(context).quizTitle,
    builder: (course) => switch (course.lesson(lessonId)) {
      final lesson? => _QuizForm(
        course: course,
        initial: lesson.quiz,
        emptyText: (l10n) => lesson.isQuiz
            ? l10n.creatorSeparateQuizEmpty
            : l10n.creatorQuizEmpty,
        save: (repository, drafts) => repository.saveQuiz(lesson.id, drafts),
        doneLocation: Routes.editLesson(course.id, lesson.id),
        aiTitle: lesson.details.title,
      ),
      null => null,
    },
  );
}

/// The entrance exam of a course: multiple choice and true/false only.
class EntranceExamEditorScreen extends StatelessWidget {
  const EntranceExamEditorScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context) => EditableCourseLoader(
    courseId: courseId,
    title: AppLocalizations.of(context).entranceTitle,
    builder: (course) => _QuizForm(
      course: course,
      initial: course.entranceExam,
      isEntrance: true,
      emptyText: (l10n) =>
          l10n.creatorEntranceIntro(ManagedCourse.entrancePassPercent),
      save: (repository, drafts) =>
          repository.saveEntranceExam(course.id, drafts),
      doneLocation: Routes.editCourse(course.id),
    ),
  );
}

/// The text fields of one question.
class _QuestionFields {
  _QuestionFields(QuestionDraft draft)
    : type = draft.type,
      prompt = TextEditingController(text: draft.prompt),
      choices = [
        if (draft.type == QuestionType.multipleChoice)
          for (final choice in draft.choices)
            TextEditingController(text: choice),
      ],
      correct = draft.correct;

  final QuestionType type;
  final TextEditingController prompt;
  final List<TextEditingController> choices;
  int? correct;

  QuestionDraft get draft => QuestionDraft(
    type: type,
    prompt: prompt.text,
    choices: [for (final choice in choices) choice.text],
    correct: correct,
  );

  void removeChoice(int index) {
    choices.removeAt(index).dispose();
    correct = switch (correct) {
      null => null,
      final value when value == index => null,
      final value when value > index => value - 1,
      final value => value,
    };
  }

  void dispose() {
    prompt.dispose();
    for (final choice in choices) {
      choice.dispose();
    }
  }
}

class _QuizForm extends ConsumerStatefulWidget {
  const _QuizForm({
    required this.course,
    required this.initial,
    required this.emptyText,
    required this.save,
    required this.doneLocation,
    this.isEntrance = false,
    this.aiTitle,
  });

  final ManagedCourse course;
  final List<QuestionDraft> initial;

  /// Shown above the questions. For an entrance exam always.
  final String Function(AppLocalizations l10n) emptyText;
  final Future<void> Function(
    CreatorRepository repository,
    List<QuestionDraft> drafts,
  )
  save;
  final String doneLocation;

  /// No typed answers, and an empty exam is allowed.
  final bool isEntrance;

  /// The title for the AI helper, or null when it is not offered.
  final String? aiTitle;

  @override
  ConsumerState<_QuizForm> createState() => _QuizFormState();
}

class _QuizFormState extends ConsumerState<_QuizForm> with SubmitState {
  late final _questions = [
    for (final question in widget.initial) _QuestionFields(question),
  ];
  var _isDirty = false;

  /// Problems are shown only after the first try to save.
  var _showProblems = false;

  @override
  void dispose() {
    for (final question in _questions) {
      question.dispose();
    }
    super.dispose();
  }

  void _change([VoidCallback? change]) => setState(() {
    change?.call();
    _isDirty = true;
  });

  void _add(QuestionType type) =>
      _change(() => _questions.add(_QuestionFields(QuestionDraft(type: type))));

  Future<void> _writeFromText(String title) async {
    final drafts = await askForQuizText(
      context,
      title: title,
      isArabic: widget.course.isArabic,
    );
    if (drafts == null || !mounted) return;
    final room = QuestionDraft.maxQuestions - _questions.length;
    _change(
      () => _questions.addAll(drafts.take(room).map(_QuestionFields.new)),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).planQuizFromText)),
    );
  }

  void _remove(_QuestionFields question) {
    _change(() => _questions.remove(question));
    // Its text fields are still on screen until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => question.dispose());
  }

  void _move(int from, int to) =>
      _change(() => _questions.insert(to, _questions.removeAt(from)));

  Future<void> _save() async {
    final drafts = [for (final question in _questions) question.draft];
    if (drafts.any((draft) => draft.problem != null)) {
      setState(() => _showProblems = true);
      return;
    }
    final saved = await submit(
      () => ref
          .read(managedCourseProvider(widget.course.id).notifier)
          .run((repository) => widget.save(repository, drafts)),
    );
    if (saved && mounted) context.go(widget.doneLocation);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canAdd = !busy && _questions.length < QuestionDraft.maxQuestions;
    final hasProblems =
        _showProblems &&
        _questions.any((question) => question.draft.problem != null);
    return UnsavedGuard(
      isDirty: _isDirty,
      child: FormPage(
        title: l10n.quizTitle,
        children: [
          Text(
            _questions.isNotEmpty && !widget.isEntrance
                ? l10n.creatorQuizIntro
                : widget.emptyText(l10n),
          ),
          if (_questions.length > 1) Text(l10n.creatorDragQuestionHelp),
          for (final (index, question) in _questions.indexed)
            _QuestionEditor(
              key: ObjectKey(question),
              canDrag: !busy && _questions.length > 1,
              onDrop: (from) => _move(from, index),
              question: question,
              number: index + 1,
              total: _questions.length,
              isArabic: widget.course.isArabic,
              showProblem: _showProblems,
              onChanged: _change,
              onDelete: () => _remove(question),
              onMoveUp: index == 0 ? null : () => _move(index, index - 1),
              onMoveDown: index == _questions.length - 1
                  ? null
                  : () => _move(index, index + 1),
            ),
          OutlinedButton.icon(
            onPressed: canAdd ? () => _add(QuestionType.multipleChoice) : null,
            icon: const Icon(Icons.add),
            label: Text(l10n.creatorAddMultipleChoice),
          ),
          OutlinedButton.icon(
            onPressed: canAdd ? () => _add(QuestionType.trueFalse) : null,
            icon: const Icon(Icons.add),
            label: Text(l10n.creatorAddTrueFalse),
          ),
          if (!widget.isEntrance)
            OutlinedButton.icon(
              onPressed: canAdd ? () => _add(QuestionType.typed) : null,
              icon: const Icon(Icons.add),
              label: Text(l10n.creatorAddTyped),
            ),
          if (widget.aiTitle case final title?)
            OutlinedButton.icon(
              onPressed: canAdd ? () => _writeFromText(title) : null,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: Text(l10n.quizTextTitle),
            ),
          if (hasProblems)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.creatorQuizIncomplete,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (failure case final failure?) FailureText(failure),
          BusyButton(label: l10n.commonSave, busy: busy, onPressed: _save),
        ],
      ),
    );
  }
}

class _QuestionEditor extends StatelessWidget {
  const _QuestionEditor({
    required this.question,
    required this.number,
    required this.total,
    required this.canDrag,
    required this.onDrop,
    required this.isArabic,
    required this.showProblem,
    required this.onChanged,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
    super.key,
  });

  final _QuestionFields question;
  final int number;
  final int total;
  final bool canDrag;

  /// Another question was dropped here. Gets its old position.
  final ValueChanged<int> onDrop;

  /// The language of the course.
  final bool isArabic;
  final bool showProblem;
  final void Function([VoidCallback? change]) onChanged;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final direction = isArabic ? TextDirection.rtl : TextDirection.ltr;
    // Learners see these two in the language of the course.
    final courseL10n = lookupAppLocalizations(Locale(isArabic ? 'ar' : 'en'));
    final choices = question.choices;
    final problem = showProblem ? question.draft.problem : null;
    return DropArea<int>(
      sideOf: (from) => DropSide.between(from, number - 1),
      onDrop: onDrop,
      child: Card(
        // Or a screen reader reads the whole card as part of the question field.
        semanticContainer: false,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DragItem<int>(
                      data: number - 1,
                      enabled: canDrag,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          spacing: Spacing.xs,
                          children: [
                            if (canDrag) const Icon(Icons.drag_indicator),
                            Expanded(
                              child: Text(
                                l10n.quizQuestionNumber(number, total),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onMoveUp,
                    tooltip: l10n.creatorMoveUp,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    onPressed: onMoveDown,
                    tooltip: l10n.creatorMoveDown,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                  IconButton(
                    onPressed: onDelete,
                    tooltip: l10n.commonDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              TextField(
                controller: question.prompt,
                textDirection: direction,
                maxLength: QuestionDraft.maxPrompt,
                inputFormatters: const [TextLimit(QuestionDraft.maxPrompt)],
                buildCounter: textLimitCounter(
                  question.prompt,
                  QuestionDraft.maxPrompt,
                ),
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(labelText: l10n.creatorQuestion),
                onChanged: (_) => onChanged(),
              ),
              Text(
                question.type == QuestionType.typed
                    ? l10n.creatorTypedHelp
                    : l10n.creatorChooseCorrect,
              ),
              if (question.type != QuestionType.typed)
                RadioGroup<int>(
                  groupValue: question.correct,
                  onChanged: (value) =>
                      onChanged(() => question.correct = value),
                  child: Column(
                    spacing: Spacing.sm,
                    children: question.type == QuestionType.trueFalse
                        ? [
                            for (final (index, label) in [
                              courseL10n.quizTrue,
                              courseL10n.quizFalse,
                            ].indexed)
                              RadioListTile<int>(
                                value: index,
                                title: Text(label),
                                contentPadding: EdgeInsets.zero,
                              ),
                          ]
                        : [
                            for (final (index, choice) in choices.indexed)
                              Row(
                                key: ObjectKey(choice),
                                children: [
                                  Semantics(
                                    label: l10n.creatorCorrectChoice(index + 1),
                                    child: Radio<int>(value: index),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: choice,
                                      textDirection: direction,
                                      maxLength: QuestionDraft.maxChoice,
                                      inputFormatters: const [
                                        TextLimit(QuestionDraft.maxChoice),
                                      ],
                                      decoration: InputDecoration(
                                        labelText: l10n.creatorChoice(
                                          index + 1,
                                        ),
                                        // Six counters would only be noise.
                                        counterText: '',
                                      ),
                                      onChanged: (_) => onChanged(),
                                    ),
                                  ),
                                  if (choices.length > QuestionDraft.minChoices)
                                    IconButton(
                                      onPressed: () => onChanged(
                                        () => question.removeChoice(index),
                                      ),
                                      tooltip: l10n.creatorRemoveChoice(
                                        index + 1,
                                      ),
                                      icon: const Icon(Icons.close),
                                    ),
                                ],
                              ),
                          ],
                  ),
                ),
              if (question.type == QuestionType.multipleChoice &&
                  choices.length < QuestionDraft.maxChoices)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () =>
                        onChanged(() => choices.add(TextEditingController())),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.creatorAddChoice),
                  ),
                ),
              if (problem != null)
                Text(switch (problem) {
                  QuestionProblem.noPrompt => l10n.creatorQuestionNoPrompt,
                  QuestionProblem.emptyChoice =>
                    l10n.creatorQuestionEmptyChoice,
                  QuestionProblem.noCorrectAnswer =>
                    l10n.creatorQuestionNoCorrect,
                }, style: TextStyle(color: colors.error)),
            ],
          ),
        ),
      ),
    );
  }
}
