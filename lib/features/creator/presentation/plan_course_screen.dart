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
import '../../../l10n/generated/app_localizations.dart';
import '../data/course_plan_repository.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';
import 'course_text_fields.dart';
import 'course_time_field.dart';
import 'creator_providers.dart';
import 'drag_to_order.dart';
import 'item_menu.dart';
import 'lesson_drop_area.dart';
import 'plan_chat_view.dart';
import 'plan_quiz_screen.dart';

/// Everything that an answer of the AI can change.
typedef _Snapshot = ({
  List<ChatMessage> messages,
  String question,
  CoursePlan? plan,
  Set<String> knownIds,
  List<String> newIds,
  Set<String> quizDone,
  Set<String> tooLittle,
});

/// The AI helper: a chat that builds a course, then a page to check and save it.
class PlanCourseScreen extends ConsumerStatefulWidget {
  const PlanCourseScreen({super.key});

  @override
  ConsumerState<PlanCourseScreen> createState() => _PlanCourseScreenState();
}

class _PlanCourseScreenState extends ConsumerState<PlanCourseScreen>
    with SubmitState {
  static const _maxReportText = 1000;

  final _form = GlobalKey<FormState>();
  final _input = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _hours = TextEditingController();
  final _minutes = TextEditingController();
  String? _inputError;

  var _messages = const <ChatMessage>[];

  /// What the course was before each answer of the AI, the latest last.
  final _undo = <_Snapshot>[];

  /// Null until the AI has built a course.
  CoursePlan? _plan;

  /// Whether the page to check the course is open, instead of the chat.
  var _isReviewing = false;

  /// Every video that the creator has given, also those taken out later.
  var _knownIds = const <String>{};

  /// Videos that the AI has not put in the course yet.
  var _newIds = const <String>[];

  /// Videos whose quiz was written, or that the creator wants without one.
  var _quizDone = const <String>{};

  /// Videos that told the AI too little for a quiz.
  var _tooLittle = const <String>{};

  /// Videos that still need a quiz from the AI.
  var _waiting = const <String>[];
  var _isWriting = false;
  AppFailure? _quizFailure;

  /// Kept when sending a report fails.
  var _reportText = '';

  @override
  void dispose() {
    _input.dispose();
    _title.dispose();
    _description.dispose();
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final text = _input.text.trim();
    if (text.isEmpty || busy) return;
    final links = PlanLinks.fromText(text);
    final error = links.unreadable > 0
        ? l10n.planUnreadable(links.unreadable)
        : links.isTooMany
        ? l10n.planTooMany
        : text.length > CoursePlan.maxMessage
        ? l10n.chatTooLong
        : null;
    setState(() => _inputError = error);
    if (error != null) return;
    FocusScope.of(context).unfocus();

    final before = _messages;
    final plan = _plan == null ? null : _currentPlan;
    final inCourse = {...?plan?.lessons.map((lesson) => lesson.videoId)};
    final isAppArabic = Localizations.localeOf(context).languageCode == 'ar';
    setState(() {
      _messages = [...before, (text: text, isMine: true)];
      _input.clear();
    });
    await submit(() async {
      try {
        final answer = await ref
            .read(coursePlanRepositoryProvider)
            .chat(
              _messages,
              links: PlanLinks(
                playlistIds: links.playlistIds,
                videoIds: {..._newIds, ...links.videoIds}.toList(),
              ),
              isAppArabic: isAppArabic,
              plan: plan,
              // Also those that the creator deleted by hand.
              leftOutIds: _knownIds.difference(inCourse).difference({
                ..._newIds,
                ...links.videoIds,
              }).toList(),
            );
        if (!mounted) return;
        setState(() {
          _undo.add((
            messages: before,
            question: text,
            plan: plan,
            knownIds: _knownIds,
            newIds: _newIds,
            quizDone: _quizDone,
            tooLittle: _tooLittle,
          ));
          _use(answer, plan, l10n);
        });
      } catch (_) {
        // The message goes back, so that nothing has to be typed again.
        if (mounted) {
          setState(() {
            _messages = before;
            _input.text = text;
          });
        }
        rethrow;
      }
    });
  }

  void _use(ChatAnswer answer, CoursePlan? old, AppLocalizations l10n) {
    final plan = answer.plan?.keepingQuizzes(old, answer.rewriteQuizIds);
    final skipped = plan?.skipped ?? 0;
    _messages = [
      ..._messages,
      (
        text: [
          answer.reply,
          if (skipped > 0) l10n.planSkipped(skipped),
        ].join('\n\n'),
        isMine: false,
      ),
    ];
    _showPlan(plan);
    _newIds = answer.newIds;
    _knownIds = {
      ...?plan?.lessons.map((lesson) => lesson.videoId),
      ...answer.leftOutIds,
      ...answer.newIds,
    };
    final rewrite = answer.rewriteQuizIds.toSet();
    _quizDone = _quizDone.difference(rewrite);
    _tooLittle = _tooLittle.difference(rewrite);
    _quizFailure = null;
  }

  void _showPlan(CoursePlan? plan) {
    _plan = plan;
    _title.text = plan?.title ?? '';
    _description.text = plan?.description ?? '';
    final minutes = plan?.minutes;
    _hours.text = minutes == null ? '' : '${minutes ~/ 60}';
    _minutes.text = minutes == null ? '' : '${minutes % 60}';
  }

  /// Back to before the last message, which can then be written differently.
  void _undoLast() => setState(() {
    final old = _undo.removeLast();
    _messages = old.messages;
    _input.text = old.question;
    _showPlan(old.plan);
    _knownIds = old.knownIds;
    _newIds = old.newIds;
    _quizDone = old.quizDone;
    _tooLittle = old.tooLittle;
    _waiting = const [];
    _quizFailure = null;
    failure = null;
  });

  Future<void> _review() async {
    final plan = _plan!;
    setState(() {
      failure = null;
      _isReviewing = true;
      _waiting = [
        if (plan.quizQuestions > 0)
          for (final lesson in plan.lessons)
            if (lesson.quiz.isEmpty && !_quizDone.contains(lesson.videoId))
              lesson.videoId,
      ];
    });
    await _writeQuizzes();
  }

  /// Drafts the quizzes in small groups, while the creator checks the course.
  /// It stops while the chat is open, where the course can still change.
  Future<void> _writeQuizzes() async {
    if (_isWriting) return;
    setState(() {
      _isWriting = true;
      _quizFailure = null;
    });
    final repository = ref.read(coursePlanRepositoryProvider);
    try {
      while (_waiting.isNotEmpty && _isReviewing) {
        final group = _waiting.take(CoursePlan.quizGroup).toList();
        final asked = _messages;
        final quizzes = await repository.draftQuizzes(
          group,
          isArabic: _plan!.isArabic,
          questions: _plan!.quizQuestions,
          instructions: _plan!.quizWishes,
        );
        if (!mounted || _plan == null) return;
        // The creator has asked for something else in the meantime.
        if (asked != _messages) continue;
        setState(() {
          _plan = _plan!.withQuizzes(quizzes);
          _quizDone = {..._quizDone, ...group};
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

  CoursePlan get _currentPlan => _plan!.withDetails(
    title: _title.text,
    description: _description.text,
    minutes: courseMinutesFrom(_hours.text, _minutes.text),
  );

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
        _undo.clear();
        _messages = const [];
        _knownIds = const {};
        _newIds = const [];
        _quizDone = const {};
        _tooLittle = const {};
        _waiting = const [];
        _isReviewing = false;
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
      () => ref.read(coursePlanRepositoryProvider).report(_suggestion, text),
    );
    if (!sent) return;
    _reportText = '';
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
  }

  /// What the AI wrote, and the course that came out of it.
  String get _suggestion => [
    for (final message in _messages)
      if (!message.isMine) message.text,
    if (_plan != null) _currentPlan.asText,
  ].reversed.join('\n\n');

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = _plan;
    if (_isReviewing && plan != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || busy) return;
          setState(() {
            failure = null;
            _plan = _currentPlan;
            _isReviewing = false;
          });
        },
        child: Form(
          key: _form,
          onChanged: () => setState(() {}),
          child: FormPage(
            title: l10n.chatReview,
            children: _reviewFields(l10n, plan),
          ),
        ),
      );
    }
    return UnsavedGuard(
      isDirty: _messages.isNotEmpty,
      child: PlanChatView(
        messages: _messages,
        plan: plan,
        input: _input,
        inputError: _inputError,
        busy: busy,
        failure: failure,
        onSend: _send,
        onReview: _review,
        onStartAgain: _startAgain,
        onUndo: _undo.isEmpty ? null : _undoLast,
        onReport: _report,
      ),
    );
  }

  List<Widget> _reviewFields(AppLocalizations l10n, CoursePlan plan) => [
    Text(l10n.planReview),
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
        onPressed: () => setState(() {
          _quizDone = {..._quizDone, ..._waiting};
          _waiting = const [];
        }),
        child: Text(l10n.planQuizzesStop),
      ),
    ],
    if (plan.quizQuestions == 0) Text(l10n.planQuizzesOff),
    if (_missingQuizzes(plan) case final count when count > 0)
      _Notice(l10n.planQuizzesMissing(count)),
    Text(l10n.creatorDragHelp),
    CourseTitleField(controller: _title, isArabic: plan.isArabic),
    CourseDescriptionField(controller: _description, isArabic: plan.isArabic),
    CourseTimeField(
      hours: _hours,
      minutes: _minutes,
      help: plan.minutes == null || plan.isTimeFixed ? null : l10n.planTimeHelp,
    ),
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
      onPressed: busy ? null : () => Navigator.maybePop(context),
      child: Text(l10n.chatBack),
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
