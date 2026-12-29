import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/course_plan_repository.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';
import 'course_text_fields.dart';
import 'creator_providers.dart';
import 'drag_to_order.dart';
import 'item_menu.dart';
import 'lesson_drop_area.dart';
import 'plan_quiz_screen.dart';

/// The AI helper: YouTube links in, a course to check and save out.
class PlanCourseScreen extends ConsumerStatefulWidget {
  const PlanCourseScreen({super.key});

  @override
  ConsumerState<PlanCourseScreen> createState() => _PlanCourseScreenState();
}

class _PlanCourseScreenState extends ConsumerState<PlanCourseScreen>
    with SubmitState {
  static const _maxReportText = 1000;

  final _form = GlobalKey<FormState>();
  final _links = TextEditingController();
  final _instructions = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool? _chosenArabic;

  /// Null until the AI has answered.
  CoursePlan? _plan;

  /// Videos that told the AI too little for a quiz.
  var _tooLittle = const <String>{};

  /// Videos that still need a quiz from the AI.
  var _waiting = const <String>[];
  var _isWriting = false;
  AppFailure? _quizFailure;

  /// Kept when sending a report fails.
  var _reportText = '';

  // A new course most likely uses the language of the app.
  bool get _isArabic =>
      _chosenArabic ?? Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _links.dispose();
    _instructions.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _organize() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await submit(() async {
      final plan = await ref
          .read(coursePlanRepositoryProvider)
          .organize(
            PlanLinks.fromText(_links.text),
            isArabic: _isArabic,
            instructions: _instructions.text,
          );
      if (!mounted) return;
      _title.text = plan.title;
      _description.text = plan.description;
      setState(() {
        _plan = plan;
        _quizFailure = null;
        _tooLittle = const {};
        _waiting = [
          if (plan.quizQuestions > 0)
            for (final section in plan.sections)
              for (final lesson in section.lessons) lesson.videoId,
        ];
      });
    });
    if (mounted && _plan != null) await _writeQuizzes();
  }

  /// Drafts the quizzes in small groups, while the creator checks the course.
  Future<void> _writeQuizzes() async {
    if (_isWriting) return;
    setState(() {
      _isWriting = true;
      _quizFailure = null;
    });
    final repository = ref.read(coursePlanRepositoryProvider);
    try {
      while (_waiting.isNotEmpty) {
        final group = _waiting.take(CoursePlan.quizGroup).toList();
        final quizzes = await repository.draftQuizzes(
          group,
          isArabic: _plan!.isArabic,
          questions: _plan!.quizQuestions,
          instructions: _instructions.text,
        );
        // Stopped, or started again with other videos.
        if (!mounted || _plan == null) return;
        setState(() {
          _plan = _plan!.withQuizzes(quizzes);
          _tooLittle = {
            ..._tooLittle,
            for (final id in group)
              if (quizzes[id]?.isEmpty ?? true) id,
          };
          _waiting = [
            for (final id in _waiting)
              if (!group.contains(id)) id,
          ];
        });
      }
    } catch (error) {
      if (mounted && _waiting.isNotEmpty) {
        setState(() => _quizFailure = asFailure(error));
      }
    } finally {
      if (mounted) setState(() => _isWriting = false);
    }
  }

  void _openQuiz(PlanLesson lesson) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PlanQuizScreen(
        lesson: lesson,
        isArabic: _plan!.isArabic,
        onChanged: (changed) => _change(
          (plan) => plan.withLessons(
            (other) => other.videoId == changed.videoId
                ? other.withQuiz(
                    changed.quiz,
                    isFromText: changed.isQuizFromText,
                  )
                : other,
          ),
        ),
      ),
    ),
  );

  CoursePlan get _currentPlan =>
      _plan!.withText(title: _title.text, description: _description.text);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    late final String id;
    final saved = await submit(
      () async => id = await ref
          .read(ownCoursesProvider.notifier)
          .createPlanned(_currentPlan),
    );
    if (saved && mounted) context.go(Routes.editCourse(id));
  }

  Future<void> _startAgain() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.planAgain,
      body: l10n.planAgainBody,
      confirm: l10n.planAgain,
      isDestructive: true,
    );
    if (confirmed && mounted) {
      setState(() {
        _plan = null;
        _waiting = const [];
        failure = null;
      });
    }
  }

  Future<void> _report() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = await showTextPrompt(
      context,
      title: l10n.planReport,
      label: l10n.planReportWhat,
      confirm: l10n.reportSend,
      maxLength: _maxReportText,
      maxLines: 6,
      initial: _reportText,
    );
    if (text == null || !mounted) return;
    _reportText = text;
    final sent = await submit(
      () => ref.read(coursePlanRepositoryProvider).report(_currentPlan, text),
    );
    if (!sent) return;
    _reportText = '';
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
  }

  void _change(CoursePlan Function(CoursePlan plan) change) =>
      setState(() => _plan = change(_plan!));

  Future<String?> _askTitle(String title, int maxLength) {
    final l10n = AppLocalizations.of(context);
    return showTextPrompt(
      context,
      title: l10n.creatorRename,
      label: l10n.creatorTitle,
      confirm: l10n.commonSave,
      maxLength: maxLength,
      initial: title,
    );
  }

  Future<void> _renameSection(int index) async {
    final section = _plan!.sections[index];
    final title = await _askTitle(section.title, ManagedSection.maxTitle);
    if (title == null || !mounted) return;
    _change(
      (plan) => plan.edited(
        (sections) => sections[index] = PlanSection(
          title: title,
          lessons: section.lessons,
        ),
      ),
    );
  }

  Future<void> _renameLesson(int section, int index) async {
    final lesson = _plan!.sections[section].lessons[index];
    final title = await _askTitle(lesson.title, LessonDetails.maxTitle);
    if (title == null || !mounted) return;
    _change(
      (plan) => plan.editedLessons(
        section,
        (lessons) => lessons[index] = lesson.renamed(title),
      ),
    );
  }

  Future<void> _moveLesson(int from, int index) async {
    final plan = _plan!;
    final to = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocalizations.of(context).planMoveTo),
        children: [
          for (final (to, section) in plan.sections.indexed)
            if (to != from)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, to),
                child: CourseText(section.title, isArabic: plan.isArabic),
              ),
        ],
      ),
    );
    if (to == null || !mounted) return;
    _change((plan) => plan.moved(from: from, lesson: index, to: to));
  }

  String? _validateLinks(String? value) {
    final l10n = AppLocalizations.of(context);
    final links = PlanLinks.fromText(value ?? '');
    if (links.unreadable > 0) return l10n.planUnreadable(links.unreadable);
    if (links.isEmpty) return l10n.planLinksInvalid;
    return links.isTooMany ? l10n.planTooMany : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = _plan;
    return UnsavedGuard(
      isDirty: plan != null || _links.text.trim().isNotEmpty,
      child: Form(
        key: _form,
        onChanged: () => setState(() {}),
        child: FormPage(
          title: l10n.planTitle,
          children: plan == null ? _askForLinks(l10n) : _review(l10n, plan),
        ),
      ),
    );
  }

  List<Widget> _askForLinks(AppLocalizations l10n) => [
    Text(l10n.planIntro),
    Text(l10n.creatorCourseLanguage),
    CourseLanguageField(
      isArabic: _isArabic,
      onChanged: busy ? null : (value) => setState(() => _chosenArabic = value),
    ),
    TextFormField(
      key: const ValueKey('links'),
      controller: _links,
      enabled: !busy,
      textDirection: TextDirection.ltr,
      autocorrect: false,
      keyboardType: TextInputType.multiline,
      minLines: 4,
      maxLines: 10,
      decoration: InputDecoration(
        labelText: l10n.planLinks,
        helperText: l10n.planLinksHelp,
        helperMaxLines: 3,
        errorMaxLines: 3,
        alignLabelWithHint: true,
      ),
      validator: _validateLinks,
    ),
    TextFormField(
      key: const ValueKey('instructions'),
      controller: _instructions,
      enabled: !busy,
      maxLength: PlanLinks.maxInstructions,
      inputFormatters: const [TextLimit(PlanLinks.maxInstructions)],
      buildCounter: textLimitCounter(_instructions, PlanLinks.maxInstructions),
      keyboardType: TextInputType.multiline,
      minLines: 2,
      maxLines: 5,
      decoration: InputDecoration(
        labelText: l10n.planInstructions,
        helperText: l10n.planInstructionsHelp,
        helperMaxLines: 3,
        alignLabelWithHint: true,
      ),
    ),
    Text(l10n.planQuizzesInfo),
    Text(l10n.planNotice, style: Theme.of(context).textTheme.bodySmall),
    if (failure case final failure?) FailureText(failure),
    BusyButton(label: l10n.planStart, busy: busy, onPressed: _organize),
    if (busy) Semantics(liveRegion: true, child: Text(l10n.planWaiting)),
  ];

  List<Widget> _review(AppLocalizations l10n, CoursePlan plan) => [
    Text(l10n.planReview),
    if (plan.skipped > 0) Text(l10n.planSkipped(plan.skipped)),
    if (_waiting.isNotEmpty) ...[
      if (_isWriting) const LinearProgressIndicator(),
      Semantics(
        liveRegion: true,
        child: Text(l10n.planQuizzesLeft(_waiting.length)),
      ),
      if (_quizFailure case final failure?) FailureText(failure),
      if (!_isWriting)
        OutlinedButton(onPressed: _writeQuizzes, child: Text(l10n.commonRetry)),
      TextButton(
        onPressed: () => setState(() => _waiting = const []),
        child: Text(l10n.planQuizzesStop),
      ),
    ],
    if (plan.quizQuestions == 0) Text(l10n.planQuizzesOff),
    if (_missingQuizzes(plan) case final count when count > 0)
      _Notice(l10n.planQuizzesMissing(count)),
    Text(l10n.creatorDragHelp),
    CourseTitleField(controller: _title, isArabic: plan.isArabic),
    CourseDescriptionField(controller: _description, isArabic: plan.isArabic),
    for (final (index, section) in plan.sections.indexed)
      _PlanSectionCard(
        section: section,
        index: index,
        isArabic: plan.isArabic,
        canDrag: !busy,
        waiting: _waiting,
        onOpenQuiz: busy ? null : _openQuiz,
        onMoveSection: (from) =>
            _change((plan) => _moveSection(plan, from, index)),
        onMoveLesson: (from, to) =>
            _change((plan) => plan.placed(from: from, to: to)),
        menu: ItemMenu(
          enabled: !busy,
          label: l10n.creatorOptionsFor(section.title),
          onRename: () => _renameSection(index),
          onDelete: () => _change(
            (plan) => plan.edited((sections) => sections.removeAt(index)),
          ),
          onMoveUp: index == 0
              ? null
              : () => _change((plan) => _moveSection(plan, index, index - 1)),
          onMoveDown: index == plan.sections.length - 1
              ? null
              : () => _change((plan) => _moveSection(plan, index, index + 1)),
        ),
        lessonMenu: (at) => ItemMenu(
          enabled: !busy,
          label: l10n.creatorOptionsFor(section.lessons[at].title),
          onRename: () => _renameLesson(index, at),
          onDelete: () => _change(
            (plan) =>
                plan.editedLessons(index, (lessons) => lessons.removeAt(at)),
          ),
          onMoveUp: at == 0 ? null : () => _moveLessonWithin(index, at, at - 1),
          onMoveDown: at == section.lessons.length - 1
              ? null
              : () => _moveLessonWithin(index, at, at + 1),
          onMoveToSection: plan.sections.length == 1
              ? null
              : () => _moveLesson(index, at),
        ),
      ),
    Text(l10n.planSaveHelp),
    Text(l10n.creatorTermsIntro),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        // On top of this page, so the plan is not lost.
        onPressed: () => context.push(Routes.profileTerms),
        child: Text(l10n.creatorTermsRead),
      ),
    ),
    if (failure case final failure?) FailureText(failure),
    BusyButton(
      label: l10n.planSave,
      busy: busy,
      // Saving now would lose the quizzes that are still being written.
      onPressed: plan.sections.isEmpty || _waiting.isNotEmpty ? null : _save,
    ),
    OutlinedButton(
      onPressed: busy ? null : _startAgain,
      child: Text(l10n.planAgain),
    ),
    TextButton.icon(
      onPressed: busy ? null : _report,
      icon: const Icon(Icons.flag_outlined),
      label: Text(l10n.planReport),
    ),
  ];

  /// Lessons that the AI wrote no quiz for, and the creator neither.
  int _missingQuizzes(CoursePlan plan) => _isWriting
      ? 0
      : [
          for (final section in plan.sections)
            for (final lesson in section.lessons)
              if (lesson.quiz.isEmpty && _tooLittle.contains(lesson.videoId))
                lesson,
        ].length;

  static CoursePlan _moveSection(CoursePlan plan, int from, int to) =>
      plan.edited(
        (sections) => sections.setAll(0, reordered(plan.sections, from, to)),
      );

  void _moveLessonWithin(int section, int from, int to) => _change(
    (plan) => plan.placed(
      from: (section: section, lesson: from),
      to: (section: section, lesson: to),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.tertiaryContainer,
          borderRadius: Radii.md,
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.sm,
            children: [
              Icon(Icons.info_outline, color: colors.onTertiaryContainer),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: colors.onTertiaryContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanSectionCard extends StatelessWidget {
  const _PlanSectionCard({
    required this.section,
    required this.index,
    required this.isArabic,
    required this.canDrag,
    required this.waiting,
    required this.onOpenQuiz,
    required this.onMoveSection,
    required this.onMoveLesson,
    required this.menu,
    required this.lessonMenu,
  });

  final PlanSection section;
  final int index;
  final bool isArabic;
  final bool canDrag;

  /// Videos whose quiz is not written yet.
  final List<String> waiting;
  final ValueChanged<PlanLesson>? onOpenQuiz;
  final ValueChanged<int> onMoveSection;
  final MoveLesson onMoveLesson;
  final Widget menu;
  final Widget Function(int index) lessonMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DropArea<int>(
      sideOf: (from) => DropSide.between(from, index),
      onDrop: onMoveSection,
      child: ListGroup(
        children: [
          LessonDropArea(
            place: (section: index, lesson: -1),
            onMove: onMoveLesson,
            child: DragItem<int>(
              data: index,
              enabled: canDrag,
              child: ListTile(
                title: CourseText(
                  section.title,
                  isArabic: isArabic,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                trailing: menu,
              ),
            ),
          ),
          for (final (at, lesson) in section.lessons.indexed)
            LessonDropArea(
              place: (section: index, lesson: at),
              onMove: onMoveLesson,
              child: DragItem<LessonPlace>(
                data: (section: index, lesson: at),
                enabled: canDrag,
                child: ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: CourseText(lesson.title, isArabic: isArabic),
                  // Says which text is YouTube's and which is the AI's.
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: Spacing.xs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.planOnYouTube(lesson.youtubeTitle)),
                        if (!waiting.contains(lesson.videoId))
                          TextButton.icon(
                            onPressed: onOpenQuiz == null
                                ? null
                                : () => onOpenQuiz!(lesson),
                            icon: Icon(
                              lesson.quiz.isEmpty
                                  ? Icons.add
                                  : Icons.quiz_outlined,
                            ),
                            label: Text(
                              lesson.quiz.isEmpty
                                  ? l10n.planQuizAdd
                                  : lesson.isQuizFromText
                                  ? l10n.planQuizCount(lesson.quiz.length)
                                  : l10n.planQuizCheck(lesson.quiz.length),
                            ),
                          ),
                      ],
                    ),
                  ),
                  trailing: lessonMenu(at),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
