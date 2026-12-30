import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/errors/failure_message.dart';
import '../../../core/links/links.dart';
import '../../../core/links/text_sharer.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/video/video_stage.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/course_time.dart';
import '../../../core/widgets/creator_line.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/due_tag.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/progress_marker.dart';
import '../../../core/widgets/progress_summary.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/video_thumbnail.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../certificates/presentation/certificate_providers.dart';
import '../../lessons/presentation/progress_controller.dart';
import '../../lessons/presentation/quiz_section.dart';
import '../../moderation/presentation/moderation_providers.dart';
import '../../profile/presentation/creator_card_provider.dart';
import '../../quizzes/domain/quiz.dart';
import '../../reviews/presentation/reviews_section.dart';
import '../domain/course.dart';
import '../domain/group_link.dart';
import 'course_hero.dart';
import 'course_providers.dart';
import 'locked_rest.dart';

/// A course's description and its lessons. Every lesson can be opened.
class CourseScreen extends ConsumerWidget {
  const CourseScreen({
    required this.courseId,
    required this.location,
    super.key,
  });

  final String courseId;

  /// This page's own address, which differs between Home and My Learning.
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(courseProvider(courseId));
    final saved = ref.watch(
      progressControllerProvider.select((state) => state.saved),
    );
    final course = value.value?.withProgress(saved);
    final next = course?.nextLesson;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.courseTitle),
        actions: [
          if (course != null) _ShareButton(course: course),
          // Nobody reports or blocks themselves.
          if (course != null &&
              course.creatorId != ref.watch(currentUserIdProvider))
            _ModerationMenu(course: course, location: location),
        ],
      ),
      body: switch (value) {
        AsyncValue(hasValue: true) =>
          course == null
              ? MessageView(
                  icon: Icons.visibility_off_outlined,
                  message: l10n.courseUnavailable,
                )
              : _CourseBody(course: course, location: location),
        AsyncValue(hasError: true, isLoading: false) => ErrorView(
          error: value.error!,
          onRetry: () => ref.invalidate(courseProvider(courseId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
      bottomNavigationBar: next == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(Spacing.md),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: Sizes.maxFormWidth,
                  ),
                  child: FilledButton(
                    onPressed: () =>
                        context.go(Routes.lesson(location, next.id)),
                    child: Text(
                      course!.isStarted
                          ? l10n.commonContinue
                          : l10n.courseStart,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Sends a link to the course, for example with WhatsApp.
class _ShareButton extends ConsumerWidget {
  const _ShareButton({required this.course});

  final Course course;

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject()! as RenderBox;
    try {
      await ref.read(textSharerProvider)(
        l10n.shareText(course.title, Links.course(course.id).toString()),
        box.localToGlobal(Offset.zero) & box.size,
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.shareFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
    tooltip: AppLocalizations.of(context).shareCourse,
    icon: const Icon(Icons.share_outlined),
    onPressed: () => _share(context, ref),
  );
}

enum _MenuAction { report, block }

/// Report the course or block its creator.
class _ModerationMenu extends ConsumerWidget {
  const _ModerationMenu({required this.course, required this.location});

  final Course course;
  final String location;

  Future<void> _block(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.blockTitle(course.creatorNickname),
      body: l10n.blockBody,
      confirm: l10n.blockConfirm,
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(blockedCreatorsProvider.notifier).block(course.creatorId);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(failureMessage(asFailure(error), l10n))),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.blockDone(course.creatorNickname))),
    );
    // The course can no longer be opened: go back to the list.
    router.go(location.split('/course/').first);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<_MenuAction>(
      tooltip: l10n.courseOptions,
      onSelected: (action) => switch (action) {
        _MenuAction.report => context.go(Routes.report(location)),
        _MenuAction.block => _block(context, ref),
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: _MenuAction.report,
          child: Text(l10n.reportCourse),
        ),
        PopupMenuItem(value: _MenuAction.block, child: Text(l10n.blockConfirm)),
      ],
    );
  }
}

class _CourseBody extends StatelessWidget {
  const _CourseBody({required this.course, required this.location});

  final Course course;
  final String location;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final intro = _CourseIntro(course: course, location: location);
    final content = [
      _CertificateCard(course: course, location: location),
      if (course.hasGroup) _GroupCard(link: course.groupLink),
      if (course.opensAt case final opensAt?)
        _LockedSections(course: course, opensAt: opensAt)
      else if (course.needsEntranceExam)
        _EntranceExam(course: course)
      else ...[
        for (final section in course.sections) ...[
          const SizedBox(height: Spacing.lg),
          CourseText(
            section.title,
            isArabic: course.isArabic,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.sm),
          ListGroup(
            children: [
              for (final lesson in section.lessons)
                _LessonTile(
                  lesson: lesson,
                  isArabic: course.isArabic,
                  isNext: lesson.id == course.nextLesson?.id,
                  onTap: () => context.go(Routes.lesson(location, lesson.id)),
                ),
            ],
          ),
        ],
        LockedRest(course: course),
      ],
      if (course.opensAt == null)
        ReviewsSection(course: course, location: location),
      const SizedBox(height: Spacing.lg),
    ];
    if (course.trailerVideoId case final trailer?) {
      return VideoStage(
        videoId: trailer,
        children: [
          Row(
            children: [
              Expanded(child: YouTubeLogo(videoId: trailer)),
              Tag(icon: Icons.movie_outlined, label: l10n.courseTrailer),
            ],
          ),
          intro,
          ...content,
        ],
      );
    }
    // The creator's own picture takes the place of the one from YouTube.
    final cover = course.intro?.coverPath != null
        ? null
        : course.lessons
              .where((lesson) => lesson.videoId != null)
              .firstOrNull
              ?.videoId;
    final about = [
      if (cover != null) ...[
        VideoThumbnail(videoId: cover),
        const SizedBox(height: Spacing.md),
      ],
      intro,
    ];
    Widget pane(List<Widget> children) =>
        ListView(padding: const EdgeInsets.all(Spacing.md), children: children);
    // Held sideways: what the course is, next to its lessons.
    return LayoutBuilder(
      builder: (context, constraints) =>
          Layout.hasTwoPanes(context, constraints)
          ? Row(
              children: [
                SizedBox(
                  width: constraints.maxWidth * Layout.firstPane,
                  child: pane(about),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pane(content)),
              ],
            )
          : pane([...about, ...content]),
    );
  }
}

/// Title, creator, facts, description and the progress so far.
class _CourseIntro extends ConsumerWidget {
  const _CourseIntro({required this.course, required this.location});

  final Course course;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Only decoration: the nickname stays when it cannot be loaded.
    final creator = ref.watch(creatorCardProvider(course.creatorId)).value;
    final quizzes = course.lessons.where((lesson) => lesson.isQuiz).length;
    final books = course.lessons.where((lesson) => lesson.isBook).length;
    final lessons = course.lessons.length - quizzes - books;
    final done = course.lessons
        .where((lesson) => lesson.progress.isCompleted)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (course.intro case final intro?)
          CourseHero(
            title: course.title,
            isArabic: course.isArabic,
            intro: intro,
          )
        else
          CourseText(
            course.title,
            isArabic: course.isArabic,
            style: theme.textTheme.headlineSmall,
          ),
        const SizedBox(height: Spacing.sm),
        CreatorLine(
          nickname: course.creatorNickname,
          picture: creator?.picture,
          learnerCount: creator?.learnerCount,
          badge: creator?.badge,
          onTap: () => context.go(Routes.person(location, course.creatorId)),
        ),
        const SizedBox(height: Spacing.md),
        Wrap(
          spacing: Spacing.md,
          runSpacing: Spacing.xs,
          children: [
            Tag(
              icon: Icons.translate,
              label: course.isArabic
                  ? l10n.languageArabic
                  : l10n.languageEnglish,
            ),
            if (lessons > 0)
              Tag(
                icon: Icons.play_circle_outline,
                label: l10n.courseLessons(lessons),
              ),
            if (books > 0)
              Tag(
                icon: Icons.menu_book_outlined,
                label: l10n.courseBooks(books),
              ),
            if (quizzes > 0)
              Tag(
                icon: Icons.quiz_outlined,
                label: l10n.courseQuizzes(quizzes),
              ),
            if (course.minutes case final minutes?)
              Tag(
                icon: Icons.timer_outlined,
                label: courseTimeText(minutes, l10n),
              ),
            if (course.opensAt case final opensAt?)
              OpeningTag(opensAt: opensAt),
            if (course.closesAt case final closesAt?)
              ClosingTimeTag(closesAt: closesAt),
          ],
        ),
        if (course.description.isNotEmpty) ...[
          const SizedBox(height: Spacing.md),
          CourseText(course.description, isArabic: course.isArabic),
        ],
        if (course.intro case final intro?) ...[
          const SizedBox(height: Spacing.md),
          CourseOutcomes(intro: intro, isArabic: course.isArabic),
        ],
        if (course.isStarted) ...[
          const SizedBox(height: Spacing.lg),
          ProgressSummary(
            done: done,
            total: course.lessons.length + course.hiddenCount,
          ),
        ],
        if (course.nextLesson == null && course.lessons.isNotEmpty) ...[
          const SizedBox(height: Spacing.sm),
          Row(
            spacing: Spacing.sm,
            children: [
              Icon(Icons.emoji_events, color: theme.colorScheme.primary),
              Expanded(
                child: Text(
                  l10n.courseCompleted,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// How to get the certificate, if the course gives one.
class _CertificateCard extends ConsumerWidget {
  const _CertificateCard({required this.course, required this.location});

  final Course course;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(certificateProgressProvider(course.id)).value;
    if (progress == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = ref.watch(authControllerProvider);
    final isReady = progress.passed == progress.total;
    final hasIt =
        isReady && ref.watch(certificateProvider(course.id)).value != null;
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.md),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              Row(
                spacing: Spacing.sm,
                children: [
                  Icon(
                    Icons.workspace_premium_outlined,
                    color: theme.colorScheme.tertiary,
                  ),
                  Expanded(
                    child: Text(
                      l10n.certificateTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              if (!isReady)
                Text(l10n.certificateProgress(progress.passed, progress.total))
              else if (status is! Registered) ...[
                Text(l10n.certificateNeedsAccount),
                FilledButton(
                  onPressed: () => context.go(Routes.profileSignUp),
                  child: Text(l10n.authCreateAccount),
                ),
              ] else ...[
                if (!hasIt) Text(l10n.certificateReady),
                FilledButton(
                  onPressed: () => context.go(Routes.certificate(location)),
                  child: Text(
                    hasIt ? l10n.certificateOpen : l10n.certificateGet,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The way to the course's group. [link] is null for guests.
class _GroupCard extends ConsumerWidget {
  const _GroupCard({required this.link});

  final String? link;

  Future<void> _open(BuildContext context, WidgetRef ref, String link) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.groupLeaveTitle,
      body: switch (groupAppOf(link)) {
        GroupApp.whatsApp => l10n.groupLeaveWhatsApp,
        GroupApp.telegram => l10n.groupLeaveTelegram,
      },
      confirm: l10n.groupOpen,
    );
    if (confirmed && context.mounted) {
      await openLink(context, ref, Uri.parse(link));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.md),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              Row(
                spacing: Spacing.sm,
                children: [
                  Icon(
                    Icons.groups_outlined,
                    color: theme.colorScheme.tertiary,
                  ),
                  Expanded(
                    child: Text(
                      l10n.groupTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              if (link case final link?) ...[
                Text(l10n.groupBody),
                OutlinedButton(
                  onPressed: () => _open(context, ref, link),
                  child: Text(switch (groupAppOf(link)) {
                    GroupApp.whatsApp => l10n.groupJoinWhatsApp,
                    GroupApp.telegram => l10n.groupJoinTelegram,
                  }),
                ),
              ] else ...[
                Text(l10n.groupNeedsAccount),
                OutlinedButton(
                  onPressed: () => context.go(Routes.profileSignUp),
                  child: Text(l10n.authCreateAccount),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What the course will have, before it opens.
class _LockedSections extends StatelessWidget {
  const _LockedSections({required this.course, required this.opensAt});

  final Course course;
  final DateTime opensAt;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.md,
    children: [
      const SizedBox(height: Spacing.xs),
      Text(
        AppLocalizations.of(context).courseLocked(dayAndTime(opensAt, context)),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      ListGroup(
        children: [
          for (final section in course.sections)
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: CourseText(section.title, isArabic: course.isArabic),
            ),
        ],
      ),
    ],
  );
}

/// The exam to pass before the lessons open. Passing it reloads the course.
class _EntranceExam extends StatelessWidget {
  const _EntranceExam({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Spacing.lg),
        Semantics(
          header: true,
          child: Text(l10n.entranceTitle, style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: Spacing.xs),
        Text(l10n.entranceLocked),
        const SizedBox(height: Spacing.md),
        ListGroup(
          children: [
            for (final section in course.sections)
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: CourseText(section.title, isArabic: course.isArabic),
              ),
          ],
        ),
        const SizedBox(height: Spacing.lg),
        QuizSection(
          lessonId: entranceExamKey(course.id),
          courseId: course.id,
          isArabic: course.isArabic,
          progress: const LessonProgress(),
          hasVideo: false,
        ),
      ],
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.lesson,
    required this.isArabic,
    required this.isNext,
    required this.onTap,
  });

  final Lesson lesson;
  final bool isArabic;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isDone = lesson.progress.isCompleted;
    final showsDue = !isDone && lesson.dueAt != null;
    final facts = [
      if (lesson.isQuiz) l10n.quizTitle,
      if (lesson.isBook)
        switch (lesson.progress.pageCount) {
          final count? => l10n.bookPagesRead(lesson.progress.pagesRead, count),
          null => l10n.bookTitle,
        },
      if (lesson.readingTime case final time? when !isDone)
        readingTimeText(time, l10n),
      if (isDone) l10n.lessonCompleted else if (isNext) l10n.lessonNext,
    ];
    return ListTile(
      selected: isNext,
      selectedTileColor: colors.primaryContainer,
      selectedColor: colors.onPrimaryContainer,
      leading: ProgressMarker(
        shape: lesson.isQuiz ? MarkerShape.diamond : MarkerShape.circle,
        state: isDone
            ? MarkerState.done
            : isNext
            ? MarkerState.next
            : MarkerState.todo,
      ),
      title: CourseText(lesson.title, isArabic: isArabic),
      subtitle: facts.isEmpty && !showsDue
          ? null
          : Wrap(
              spacing: Spacing.md,
              runSpacing: Spacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final fact in facts) Text(fact),
                if (showsDue)
                  DueTag(
                    dueAt: lesson.dueAt!,
                    isLate: lesson.isLateAt(DateTime.now()),
                  ),
              ],
            ),
      onTap: onTap,
    );
  }
}
