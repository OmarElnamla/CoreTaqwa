import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/course_time.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../data/creator_repository.dart';
import '../domain/course_plan.dart';
import '../domain/managed_course.dart';
import 'course_schedule_fields.dart';
import 'course_status_view.dart';
import 'creator_providers.dart';
import 'drag_to_order.dart';
import 'group_link_dialog.dart';
import 'item_menu.dart';
import 'lesson_drop_area.dart';

/// A creator's own course: its content, and its way to being public.
class CourseEditorScreen extends ConsumerWidget {
  const CourseEditorScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(managedCourseProvider(courseId));
    // After a failed reload the old content is still there, but outdated.
    if (value.value case final course? when !value.hasError) {
      return _CourseEditor(course: course);
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.creatorEditCourse)),
      body: value.isLoading
          ? const Center(child: CircularProgressIndicator())
          : value.hasError
          ? ErrorView(
              error: value.error!,
              onRetry: () => ref.invalidate(managedCourseProvider(courseId)),
            )
          : MessageView(
              icon: Icons.visibility_off_outlined,
              message: l10n.courseUnavailable,
            ),
    );
  }
}

class _CourseEditor extends ConsumerStatefulWidget {
  const _CourseEditor({required this.course});

  final ManagedCourse course;

  @override
  ConsumerState<_CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends ConsumerState<_CourseEditor> with SubmitState {
  var _problems = const <CourseProblem>[];

  /// Typed for a new section that could not be saved.
  var _unsavedTitle = '';

  /// The new order while it is being saved, so that nothing jumps back.
  List<ManagedSection>? _moved;

  ManagedCourse get _course => widget.course;
  ManagedCourseController get _controller =>
      ref.read(managedCourseProvider(_course.id).notifier);

  Future<bool> _run(Future<void> Function(CreatorRepository) change) {
    setState(() => _problems = const []);
    return submit(() => _controller.run(change));
  }

  Future<void> _showWhile(
    List<ManagedSection> sections,
    Future<void> Function(CreatorRepository) save,
  ) async {
    if (busy) return;
    setState(() => _moved = sections);
    await _run(save);
    if (mounted) setState(() => _moved = null);
  }

  Future<void> _moveSection(int from, int to) {
    final sections = reordered(_course.sections, from, to);
    return _showWhile(
      sections,
      (repository) => repository.reorderSections(_course.id, [
        for (final section in sections) section.id,
      ]),
    );
  }

  Future<void> _moveLesson(ManagedSection section, int from, int to) {
    final lessons = reordered(section.lessons, from, to);
    return _showWhile(
      [
        for (final item in _course.sections)
          item.id == section.id
              ? ManagedSection(id: item.id, title: item.title, lessons: lessons)
              : item,
      ],
      (repository) => repository.reorderLessons(section.id, [
        for (final lesson in lessons) lesson.id,
      ]),
    );
  }

  Future<void> _submitForReview() => submit(() async {
    final problems = await _controller.submit();
    if (mounted) setState(() => _problems = problems);
  });

  Future<void> _editPublished() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.creatorReopenTitle,
      body: ref.read(isTrustedProvider).value ?? false
          ? l10n.creatorReopenTrustedBody
          : l10n.creatorReopenBody,
      confirm: l10n.creatorReopen,
    );
    if (confirmed && mounted) await submit(_controller.returnToDraft);
  }

  Future<void> _openAgain() async {
    final choice = await showOpenAgainDialog(
      context,
      days: _course.details.openDays,
    );
    if (choice == null || !mounted) return;
    await submit(
      () => _controller.openAgain(days: choice.days, closesAt: choice.closesAt),
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.creatorDeleteCourseTitle,
      body: l10n.creatorDeleteCourseBody,
      confirm: l10n.commonDelete,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    if (await submit(_controller.delete) && mounted) context.go(Routes.create);
  }

  Future<void> _copy() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.creatorCopy,
      body: l10n.creatorCopyBody,
      confirm: l10n.creatorCopyConfirm,
    );
    if (!confirmed || !mounted) return;
    late final String id;
    final done = await submit(
      () async =>
          id = await ref.read(ownCoursesProvider.notifier).copy(_course.id),
    );
    if (!done || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(l10n.creatorCopied)));
    context.go(Routes.editCourse(id));
  }

  Future<void> _editGroup() async {
    final choice = await showGroupLinkDialog(
      context,
      current: _course.groupLink,
    );
    if (choice != null && mounted && choice.link != _course.groupLink) {
      await _run((repository) => repository.saveGroup(_course.id, choice.link));
    }
  }

  Future<void> _addSection() async {
    final l10n = AppLocalizations.of(context);
    final title = await showTextPrompt(
      context,
      title: l10n.creatorAddSection,
      label: l10n.creatorTitle,
      confirm: l10n.commonSave,
      maxLength: ManagedSection.maxTitle,
      initial: _unsavedTitle,
    );
    if (title == null || !mounted) return;
    _unsavedTitle = title;
    if (await _run((repository) => repository.addSection(_course.id, title))) {
      _unsavedTitle = '';
    }
  }

  Future<void> _renameSection(ManagedSection section) async {
    final l10n = AppLocalizations.of(context);
    final title = await showTextPrompt(
      context,
      title: l10n.creatorRename,
      label: l10n.creatorTitle,
      confirm: l10n.commonSave,
      maxLength: ManagedSection.maxTitle,
      initial: section.title,
    );
    if (title != null && mounted) {
      await _run((repository) => repository.renameSection(section.id, title));
    }
  }

  Future<void> _deleteSection(ManagedSection section) async {
    final l10n = AppLocalizations.of(context);
    final confirmed =
        section.lessons.isEmpty ||
        await showConfirmation(
          context,
          title: l10n.creatorDeleteSectionTitle,
          body: l10n.creatorDeleteSectionBody,
          confirm: l10n.commonDelete,
          isDestructive: true,
        );
    if (confirmed && mounted) {
      await _run((repository) => repository.deleteSection(section.id));
    }
  }

  Future<void> _deleteLesson(ManagedLesson lesson) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: lesson.isQuiz
          ? l10n.creatorDeleteQuizTitle
          : l10n.creatorDeleteLessonTitle,
      body: lesson.isQuiz
          ? l10n.creatorDeleteQuizBody
          : l10n.creatorDeleteLessonBody,
      confirm: l10n.commonDelete,
      isDestructive: true,
    );
    if (confirmed && mounted) {
      await _run((repository) => repository.deleteLesson(lesson.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final canEdit = _course.status.isEditable;
    final isTrusted = ref.watch(isTrustedProvider).value ?? false;
    final sections = _moved ?? _course.sections;
    return FormPage(
      title: l10n.creatorEditCourse,
      children: [
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            CourseStatusLabel(
              status: _course.status,
              isClosed: _course.isClosed,
            ),
            CourseExtras(course: _course),
          ],
        ),
        if (_course.status == CourseStatus.rejected)
          RejectionReason(reason: _course.rejectionReason ?? ''),
        CourseText(
          _course.details.title,
          isArabic: _course.isArabic,
          style: theme.textTheme.headlineSmall,
        ),
        if (_course.details.description.isNotEmpty)
          CourseText(_course.details.description, isArabic: _course.isArabic),
        if (canEdit)
          OutlinedButton(
            onPressed: () => context.go(Routes.courseDetails(_course.id)),
            child: Text(l10n.creatorEditDetails),
          ),
        ListGroup(
          children: [
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: Text(l10n.introTitle),
              subtitle: Text(
                _course.intro == null ? l10n.introNone : l10n.introDone,
              ),
              trailing: canEdit ? const Icon(Icons.chevron_right) : null,
              onTap: canEdit
                  ? () => context.go(Routes.editIntro(_course.id))
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: Text(l10n.statsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(Routes.courseStats(_course.id)),
            ),
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(l10n.entranceTitle),
              subtitle: Text(
                _course.entranceExam.isEmpty
                    ? l10n.creatorEntranceNone
                    : l10n.creatorEntranceCount(_course.entranceExam.length),
              ),
              trailing: canEdit ? const Icon(Icons.chevron_right) : null,
              onTap: canEdit
                  ? () => context.go(Routes.editEntranceExam(_course.id))
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(l10n.certificateTitle),
              subtitle: Text(
                _course.hasCertificate
                    ? l10n.certificateOn
                    : l10n.certificateOff,
              ),
              trailing: canEdit ? const Icon(Icons.chevron_right) : null,
              onTap: canEdit
                  ? () => context.go(Routes.editCertificate(_course.id))
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text(l10n.groupTitle),
              subtitle: _course.groupLink == null
                  ? Text(l10n.groupNone)
                  : Text(_course.groupLink!, textDirection: TextDirection.ltr),
              trailing: canEdit ? const Icon(Icons.chevron_right) : null,
              onTap: canEdit && !busy ? _editGroup : null,
            ),
            // Admins read the courses of others here too, but copy only theirs.
            if (_course.creatorId == ref.watch(currentUserIdProvider))
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: Text(l10n.creatorCopy),
                enabled: !busy,
                onTap: _copy,
              ),
          ],
        ),
        if (canEdit &&
            (sections.length > 1 || sections.any((s) => s.lessons.length > 1)))
          Text(l10n.creatorDragHelp),
        for (final (index, section) in sections.indexed)
          _SectionCard(
            course: _course,
            section: section,
            index: index,
            canDrag: canEdit && !busy,
            onMoveSection: (from) => _moveSection(from, index),
            onMoveLesson: (from, to) => _moveLesson(
              section,
              from.lesson,
              to.lesson < 0 ? 0 : to.lesson,
            ),
            menu: canEdit
                ? ItemMenu(
                    enabled: !busy,
                    label: l10n.creatorOptionsFor(section.title),
                    onRename: () => _renameSection(section),
                    onDelete: () => _deleteSection(section),
                    onMoveUp: index == 0
                        ? null
                        : () => _moveSection(index, index - 1),
                    onMoveDown: index == sections.length - 1
                        ? null
                        : () => _moveSection(index, index + 1),
                  )
                : null,
            lessonMenu: canEdit
                ? (lesson) {
                    final at = section.lessons.indexOf(lesson);
                    void move(int to) => _moveLesson(section, at, to);
                    return ItemMenu(
                      enabled: !busy,
                      label: l10n.creatorOptionsFor(lesson.details.title),
                      onDelete: () => _deleteLesson(lesson),
                      onMoveUp: at == 0 ? null : () => move(at - 1),
                      onMoveDown: at == section.lessons.length - 1
                          ? null
                          : () => move(at + 1),
                    );
                  }
                : null,
          ),
        if (canEdit)
          OutlinedButton.icon(
            onPressed: busy ? null : _addSection,
            icon: const Icon(Icons.add),
            label: Text(l10n.creatorAddSection),
          ),
        if (_problems.isNotEmpty) _ProblemList(problems: _problems),
        if (failure case final failure?) FailureText(failure),
        ...switch (_course.status) {
          CourseStatus.draft || CourseStatus.rejected => [
            if (isTrusted) Text(l10n.creatorPublishHelp),
            BusyButton(
              label: isTrusted ? l10n.creatorPublish : l10n.creatorSubmit,
              busy: busy,
              onPressed: _submitForReview,
            ),
            TextButton(
              onPressed: busy ? null : _delete,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              child: Text(l10n.creatorDeleteCourse),
            ),
          ],
          CourseStatus.pendingReview => [
            Text(l10n.creatorPendingBody),
            BusyButton(
              label: l10n.creatorWithdraw,
              busy: busy,
              onPressed: () => submit(_controller.returnToDraft),
            ),
          ],
          CourseStatus.published when _course.isClosed => [
            Text(l10n.creatorClosedBody),
            BusyButton(
              label: l10n.creatorOpenAgain,
              busy: busy,
              onPressed: _openAgain,
            ),
            OutlinedButton(
              onPressed: busy ? null : _editPublished,
              child: Text(l10n.creatorReopen),
            ),
          ],
          CourseStatus.published => [
            Text(
              _course.isUpcoming
                  ? l10n.creatorUpcomingBody
                  : l10n.creatorPublishedBody,
            ),
            BusyButton(
              label: l10n.creatorReopen,
              busy: busy,
              onPressed: _editPublished,
            ),
          ],
        },
      ],
    );
  }
}

/// The trailer and the schedule, if any.
class CourseExtras extends StatelessWidget {
  const CourseExtras({required this.course, super.key});

  final ManagedCourse course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isPublished = course.status == CourseStatus.published;
    // The server only sets the time that counts when the course is approved.
    final closesAt = isPublished ? course.closesAt : course.details.closesAt;
    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        if (course.details.trailerVideoId != null)
          Tag(icon: Icons.movie_outlined, label: l10n.courseTrailer),
        if (course.details.minutes case final minutes?)
          Tag(icon: Icons.timer_outlined, label: courseTimeText(minutes, l10n)),
        if (course.details.opensAt case final opensAt?
            when !isPublished || course.isUpcoming)
          OpeningTag(opensAt: opensAt),
        if (closesAt != null && !course.isClosed)
          ClosingTimeTag(closesAt: closesAt)
        else if (!isPublished && course.details.openDays != null)
          Tag(
            icon: Icons.schedule,
            tone: TagTone.time,
            label: l10n.creatorOpenDays(course.details.openDays!),
          ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.course,
    required this.section,
    required this.index,
    required this.canDrag,
    required this.onMoveSection,
    required this.onMoveLesson,
    required this.menu,
    required this.lessonMenu,
  });

  final ManagedCourse course;
  final ManagedSection section;
  final int index;
  final bool canDrag;
  final ValueChanged<int> onMoveSection;
  final MoveLesson onMoveLesson;

  /// Null while the course is locked.
  final Widget? menu;
  final Widget Function(ManagedLesson lesson)? lessonMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canEdit = menu != null;
    return DropArea<int>(
      sideOf: (from) => DropSide.between(from, index),
      onDrop: onMoveSection,
      child: ListGroup(
        children: [
          LessonDropArea(
            place: (section: index, lesson: -1),
            isSameSectionOnly: true,
            onMove: onMoveLesson,
            child: DragItem<int>(
              data: index,
              enabled: canDrag,
              child: ListTile(
                title: CourseText(
                  section.title,
                  isArabic: course.isArabic,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                trailing: menu,
              ),
            ),
          ),
          for (final (at, lesson) in section.lessons.indexed)
            LessonDropArea(
              place: (section: index, lesson: at),
              isSameSectionOnly: true,
              onMove: onMoveLesson,
              child: DragItem<LessonPlace>(
                data: (section: index, lesson: at),
                enabled: canDrag,
                child: ListTile(
                  leading: Icon(
                    lesson.isQuiz
                        ? Icons.quiz_outlined
                        : lesson.details.isBook
                        ? Icons.menu_book_outlined
                        : Icons.play_circle_outline,
                  ),
                  title: CourseText(
                    lesson.details.title,
                    isArabic: course.isArabic,
                  ),
                  subtitle: Text(
                    [
                      lesson.isQuiz
                          ? l10n.creatorSeparateQuizCount(lesson.quiz.length)
                          : l10n.creatorQuestionCount(lesson.quiz.length),
                      if (lesson.details.unlocksNext) l10n.creatorUnlocksNext,
                      if (lesson.recordings.isNotEmpty)
                        l10n.recordingCount(lesson.recordings.length),
                      if (lesson.details.dueAt case final dueAt?)
                        l10n.dueBy(dayAndTime(dueAt, context)),
                    ].join('\n'),
                  ),
                  trailing: lessonMenu?.call(lesson),
                  onTap: canEdit
                      ? () =>
                            context.go(Routes.editLesson(course.id, lesson.id))
                      : null,
                ),
              ),
            ),
          if (section.lessons.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: Text(l10n.creatorSectionEmpty),
            ),
          if (canEdit)
            Padding(
              padding: const EdgeInsets.all(Spacing.xs),
              child: Wrap(
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        context.go(Routes.newLesson(course.id, section.id)),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.creatorAddLesson),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        context.go(Routes.newQuiz(course.id, section.id)),
                    icon: const Icon(Icons.quiz_outlined),
                    label: Text(l10n.creatorAddQuiz),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        context.go(Routes.newBook(course.id, section.id)),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(l10n.bookAdd),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Why the course could not be submitted.
class _ProblemList extends StatelessWidget {
  const _ProblemList({required this.problems});

  final List<CourseProblem> problems;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: Radii.md,
        ),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: colors.onErrorContainer),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Spacing.xs,
              children: [
                Text(l10n.creatorNotSubmitted),
                for (final problem in problems)
                  Text(switch (problem) {
                    CourseProblem.noSections => l10n.creatorNoSections,
                    CourseProblem.emptySection => l10n.creatorEmptySection,
                    CourseProblem.emptyQuiz => l10n.creatorEmptyQuiz,
                    CourseProblem.emptyBook => l10n.creatorEmptyBook,
                    CourseProblem.emptyLesson => l10n.creatorEmptyLesson,
                    CourseProblem.missingAnswer => l10n.creatorMissingAnswer,
                    CourseProblem.certificateWithoutQuiz =>
                      l10n.creatorCertificateWithoutQuiz,
                    CourseProblem.gateWithoutQuiz =>
                      l10n.creatorGateWithoutQuiz,
                    CourseProblem.closingPassed => l10n.creatorClosingPassed,
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
