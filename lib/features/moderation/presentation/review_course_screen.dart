import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/certificates/certificate_view.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/files/course_file.dart';
import '../../../core/links/links.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/video/lesson_player.dart';
import '../../../core/video/video_stage.dart';
import '../../../core/widgets/closing_tag.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/course_time.dart';
import '../../../core/widgets/creator_line.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/list_group.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../certificates/presentation/certificate_providers.dart';
import '../../courses/presentation/course_hero.dart';
import '../../courses/presentation/course_providers.dart';
import '../../creator/domain/managed_course.dart';
import '../../creator/presentation/creator_providers.dart';
import '../../lessons/presentation/book_reader_screen.dart';
import '../../lessons/presentation/recordings_section.dart';
import '../../profile/presentation/creator_card_provider.dart';
import '../data/moderation_repository.dart';
import '../domain/moderation.dart';
import 'moderation_providers.dart';

/// Everything an admin needs to decide about one course.
class ReviewCourseScreen extends ConsumerWidget {
  const ReviewCourseScreen({
    required this.courseId,
    required this.listLocation,
    super.key,
  });

  final String courseId;

  /// The queue or the reports, whichever the course was opened from.
  final String listLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(managedCourseProvider(courseId));
    if (value.value case final course?) {
      return _Review(course: course, listLocation: listLocation);
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewTitle)),
      body: value.hasValue
          ? MessageView(
              icon: Icons.visibility_off_outlined,
              message: l10n.courseUnavailable,
            )
          : value.hasError && !value.isLoading
          ? ErrorView(
              error: value.error!,
              onRetry: () => ref.invalidate(managedCourseProvider(courseId)),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

/// The certificate, which can hold a picture of the creator.
class _CertificateReview extends ConsumerWidget {
  const _CertificateReview({required this.course});

  final ManagedCourse course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = certificateDesignProvider(course.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        Text(
          l10n.certificateTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        switch (ref.watch(provider)) {
          AsyncData(value: final design?) => CertificateView(
            design: design,
            text: (
              name: l10n.certificateSampleName,
              courseTitle: course.details.title,
              creatorNickname: course.creatorNickname,
              isArabic: course.isArabic,
              date: DateTime.now(),
            ),
          ),
          AsyncError(:final error, isLoading: false) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(provider),
          ),
          _ => LinearProgressIndicator(semanticsLabel: l10n.commonLoading),
        },
      ],
    );
  }
}

class _Review extends ConsumerStatefulWidget {
  const _Review({required this.course, required this.listLocation});

  final ManagedCourse course;
  final String listLocation;

  @override
  ConsumerState<_Review> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<_Review> with SubmitState {
  /// One lesson is open at a time, so only one video player exists.
  String? _openLessonId;

  /// Stands for the trailer in [_openLessonId].
  static const _trailer = 'trailer';

  void _toggle(String id) =>
      setState(() => _openLessonId = id == _openLessonId ? null : id);

  /// Kept when sending fails, so that it need not be typed again.
  var _reason = '';

  ManagedCourse get _course => widget.course;

  Future<void> _decide(
    Future<void> Function(ModerationRepository repository) decision,
    String message,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await submit(
      () => decision(ref.read(moderationRepositoryProvider)),
    );
    if (!mounted) return;
    if (done) {
      ref
        ..invalidate(reviewQueueProvider)
        ..invalidate(openReportsProvider)
        ..invalidate(publishedCoursesProvider);
      messenger.showSnackBar(SnackBar(content: Text(message)));
      context.go(widget.listLocation);
    } else if (failure case ValidationFailure(
      reason: ValidationReason.courseChanged,
    )) {
      // Show the new version, with the explanation above the buttons.
      ref
        ..invalidate(managedCourseProvider(_course.id))
        ..invalidate(reviewQueueProvider);
    }
  }

  Future<void> _approve() => _decide(
    (repository) =>
        repository.approve(_course.id, submittedAt: _course.submittedAt!),
    AppLocalizations.of(context).reviewApproved,
  );

  Future<void> _rejectOrRemove() async {
    final l10n = AppLocalizations.of(context);
    final isPublished = _course.status == CourseStatus.published;
    final reason = await showTextPrompt(
      context,
      title: isPublished ? l10n.reviewRemove : l10n.reviewReject,
      label: l10n.reviewReason,
      confirm: isPublished ? l10n.reviewRemove : l10n.reviewReject,
      maxLength: maxDecisionReason,
      maxLines: 6,
      initial: _reason,
    );
    if (reason == null || !mounted) return;
    _reason = reason;
    await _decide(
      (repository) => isPublished
          ? repository.remove(_course.id, reason)
          : repository.reject(
              _course.id,
              submittedAt: _course.submittedAt!,
              reason: reason,
            ),
      isPublished ? l10n.reviewRemoved : l10n.reviewRejected,
    );
  }

  Future<void> _removePicture() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.pictureRemove,
      body: l10n.pictureRemoveBody,
      confirm: l10n.pictureRemove,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final done = await submit(
      () => ref
          .read(moderationRepositoryProvider)
          .removePicture(_course.creatorId),
    );
    if (!done || !mounted) return;
    ref.invalidate(creatorCardProvider(_course.creatorId));
    messenger.showSnackBar(SnackBar(content: Text(l10n.pictureRemoved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isArabic = _course.isArabic;
    final creator = ref.watch(creatorCardProvider(_course.creatorId)).value;
    final email = ref.watch(creatorEmailProvider(_course.creatorId));
    return FormPage(
      title: l10n.reviewTitle,
      children: [
        if (_course.intro case final intro?) ...[
          CourseHero(
            title: _course.details.title,
            isArabic: isArabic,
            intro: intro,
          ),
          CourseOutcomes(intro: intro, isArabic: isArabic),
        ] else
          CourseText(
            _course.details.title,
            isArabic: isArabic,
            style: theme.textTheme.headlineSmall,
          ),
        CreatorLine(
          nickname: _course.creatorNickname,
          picture: creator?.picture,
          learnerCount: creator?.learnerCount,
          badge: creator?.badge,
          onTap: () => context.go(
            Routes.person(
              Routes.review(widget.listLocation, _course.id),
              _course.creatorId,
            ),
          ),
        ),
        if (creator?.picture != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: busy ? null : _removePicture,
              icon: const Icon(Icons.hide_image_outlined),
              label: Text(l10n.pictureRemove),
            ),
          ),
        switch (email) {
          AsyncData(:final value) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: SelectableText(
              value ?? '',
              textDirection: TextDirection.ltr,
            ),
          ),
          AsyncError(isLoading: false) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(creatorEmailProvider(_course.creatorId)),
              child: Text(l10n.reviewEmailRetry),
            ),
          ),
          _ => LinearProgressIndicator(semanticsLabel: l10n.commonLoading),
        },
        if (_course.details.minutes case final minutes?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Tag(
              icon: Icons.timer_outlined,
              label: courseTimeText(minutes, l10n),
            ),
          ),
        if (_course.details.opensAt case final opensAt?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OpeningTag(opensAt: opensAt),
          ),
        if (_course.details.closesAt case final closesAt?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ClosingTimeTag(closesAt: closesAt),
          ),
        if (_course.details.openDays case final days?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Tag(
              icon: Icons.schedule,
              tone: TagTone.time,
              label: l10n.creatorOpenDays(days),
            ),
          ),
        if (_course.details.description.isNotEmpty)
          CourseText(_course.details.description, isArabic: isArabic),
        if (_course.details.trailerVideoId case final trailer?)
          _ItemReview(
            title: Text(l10n.courseTrailer),
            videoId: trailer,
            isArabic: isArabic,
            isOpen: _openLessonId == _trailer,
            onTap: () => _toggle(_trailer),
          ),
        for (final section in _course.sections) ...[
          CourseText(
            section.title,
            isArabic: isArabic,
            style: theme.textTheme.titleMedium,
          ),
          for (final lesson in section.lessons)
            _ItemReview(
              title: CourseText(lesson.details.title, isArabic: isArabic),
              subtitle: [
                lesson.isQuiz
                    ? l10n.creatorSeparateQuizCount(lesson.quiz.length)
                    : l10n.creatorQuestionCount(lesson.quiz.length),
                if (lesson.details.unlocksNext) l10n.creatorUnlocksNext,
                if (lesson.details.readingTime case final time?)
                  readingTimeText(time, l10n),
              ].join('\n'),
              videoId: lesson.details.videoId,
              files: lesson.files,
              quiz: lesson.quiz,
              passPercent: lesson.details.passPercent,
              isSingleAttempt: lesson.details.isSingleAttempt,
              isArabic: isArabic,
              isOpen: lesson.id == _openLessonId,
              onTap: () => _toggle(lesson.id),
            ),
        ],
        if (_course.hasCertificate) _CertificateReview(course: _course),
        if (_course.groupLink case final link?)
          ListGroup(
            children: [
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(l10n.groupTitle),
                subtitle: Text(link, textDirection: TextDirection.ltr),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => openLink(context, ref, Uri.parse(link)),
              ),
            ],
          ),
        if (failure case final failure?) FailureText(failure),
        ...switch (_course.status) {
          CourseStatus.pendingReview => [
            BusyButton(
              label: l10n.reviewApprove,
              busy: busy,
              onPressed: _approve,
            ),
            OutlinedButton(
              onPressed: busy ? null : _rejectOrRemove,
              child: Text(l10n.reviewReject),
            ),
          ],
          CourseStatus.published => [
            BusyButton(
              label: l10n.reviewRemove,
              busy: busy,
              onPressed: _rejectOrRemove,
            ),
          ],
          CourseStatus.draft ||
          CourseStatus.rejected => [Text(l10n.reviewNotWaiting)],
        },
      ],
    );
  }
}

/// The trailer, a lesson or a separate quiz. Tapping it shows the content.
class _ItemReview extends StatelessWidget {
  const _ItemReview({
    required this.title,
    required this.videoId,
    required this.isArabic,
    required this.isOpen,
    required this.onTap,
    this.subtitle,
    this.files = const [],
    this.quiz = const [],
    this.passPercent = 0,
    this.isSingleAttempt = false,
  });

  final Widget title;
  final String? subtitle;

  /// Null for a book and a separate quiz.
  final String? videoId;
  final List<CourseFile> files;
  final List<QuestionDraft> quiz;
  final int passPercent;
  final bool isSingleAttempt;
  final bool isArabic;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: isOpen,
            child: ListTile(
              leading: Icon(
                videoId != null
                    ? Icons.play_circle_outline
                    : files.any((file) => file.isBook)
                    ? Icons.menu_book_outlined
                    : files.isNotEmpty
                    ? Icons.movie_outlined
                    : Icons.quiz_outlined,
              ),
              title: title,
              subtitle: subtitle == null ? null : Text(subtitle!),
              trailing: Icon(isOpen ? Icons.expand_less : Icons.expand_more),
              onTap: onTap,
            ),
          ),
          if (isOpen) ...[
            if (videoId case final videoId?) ...[
              LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  height: max(minPlayerHeight, constraints.maxWidth * 9 / 16),
                  child: _ReviewPlayer(videoId: videoId),
                ),
              ),
              YouTubeLogo(videoId: videoId),
            ],
            for (final file in files)
              if (file.isBook)
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(l10n.bookOpen),
                  onTap: () => openBookReader(context, file: file),
                )
              else
                RecordingTile(file: file, isArabic: isArabic),
            if (quiz.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(Spacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Spacing.md,
                  children: [
                    Text(l10n.quizPassMark(passPercent)),
                    if (isSingleAttempt) Text(l10n.quizSingleAttempt),
                    for (final question in quiz)
                      _QuestionReview(question: question, isArabic: isArabic),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The player, or why the video cannot be watched.
class _ReviewPlayer extends ConsumerStatefulWidget {
  const _ReviewPlayer({required this.videoId});

  final String videoId;

  @override
  ConsumerState<_ReviewPlayer> createState() => _ReviewPlayerState();
}

class _ReviewPlayerState extends ConsumerState<_ReviewPlayer> {
  PlayerProblem? _problem;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (_problem) {
      null => ref.watch(lessonPlayerBuilderProvider)(
        videoId: widget.videoId,
        onReading: (_) {},
        onProblem: (problem) {
          if (mounted) setState(() => _problem = problem);
        },
      ),
      PlayerProblem.unavailable => MessageView(
        icon: Icons.videocam_off_outlined,
        message: l10n.lessonVideoUnavailable,
      ),
      PlayerProblem.notLoaded => MessageView(
        icon: Icons.cloud_off_outlined,
        message: l10n.lessonVideoNotLoaded,
        actions: [
          OutlinedButton(
            onPressed: () => setState(() => _problem = null),
            child: Text(l10n.commonRetry),
          ),
        ],
      ),
    };
  }
}

class _QuestionReview extends StatelessWidget {
  const _QuestionReview({required this.question, required this.isArabic});

  final QuestionDraft question;
  final bool isArabic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.xs,
      children: [
        CourseText(
          question.prompt,
          isArabic: isArabic,
          style: theme.textTheme.titleSmall,
        ),
        if (question.type == QuestionType.typed) Text(l10n.reviewTyped),
        for (final (index, choice) in question.choices.indexed)
          Row(
            children: [
              Icon(
                index == question.correct
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                color: index == question.correct
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                semanticLabel: index == question.correct
                    ? l10n.reviewCorrectChoice
                    : null,
              ),
              const SizedBox(width: Spacing.sm),
              Expanded(child: CourseText(choice, isArabic: isArabic)),
            ],
          ),
      ],
    );
  }
}
