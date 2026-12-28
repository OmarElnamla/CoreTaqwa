import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/video/lesson_player.dart';
import '../../../core/video/video_stage.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/tag.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../../quizzes/presentation/quiz_controller.dart';
import '../domain/watch_tracker.dart';
import 'progress_controller.dart';
import 'quiz_section.dart';

/// Plays one lesson and records what was watched.
class LessonScreen extends ConsumerWidget {
  const LessonScreen({
    required this.courseId,
    required this.lessonId,
    required this.courseLocation,
    super.key,
  });

  final String courseId;
  final String lessonId;

  /// The address of the course page this lesson was opened from.
  final String courseLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(courseProvider(courseId));
    final course = value.value;
    final lesson = course?.lesson(lessonId);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          lesson?.isQuiz ?? false ? l10n.quizTitle : l10n.lessonTitle,
        ),
      ),
      body: switch (value) {
        AsyncValue(hasValue: true) =>
          course == null || lesson == null
              ? MessageView(
                  icon: Icons.visibility_off_outlined,
                  message: l10n.courseUnavailable,
                )
              : switch (lesson.videoId) {
                  final videoId? => _LessonBody(
                    // A new lesson starts with a new player and tracker.
                    key: ValueKey(lessonId),
                    course: course,
                    lesson: lesson,
                    videoId: videoId,
                    courseLocation: courseLocation,
                  ),
                  null => _QuizBody(
                    key: ValueKey(lessonId),
                    course: course,
                    lesson: lesson,
                    courseLocation: courseLocation,
                  ),
                },
        AsyncValue(hasError: true, isLoading: false) => ErrorView(
          error: value.error!,
          onRetry: () => ref.invalidate(courseProvider(courseId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// A quiz that stands alone between the lessons.
class _QuizBody extends ConsumerWidget {
  const _QuizBody({
    required this.course,
    required this.lesson,
    required this.courseLocation,
    super.key,
  });

  final Course course;
  final Lesson lesson;
  final String courseLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final progress =
        ref.watch(progressControllerProvider).saved[lesson.id] ??
        lesson.progress;
    // Watched here, not only below, so scrolling never clears the answers.
    final quiz = ref.watch(quizControllerProvider(lesson.id));
    if (quiz.hasValue && quiz.value == null) {
      return MessageView(
        icon: Icons.quiz_outlined,
        message: l10n.quizUnavailable,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        CourseText(
          lesson.title,
          isArabic: course.isArabic,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.sm),
        if (progress.isCompleted)
          const _Completed()
        else
          Text(l10n.quizItemRule),
        const SizedBox(height: Spacing.lg),
        QuizSection(
          lessonId: lesson.id,
          isArabic: course.isArabic,
          progress: progress,
          hasVideo: false,
        ),
        _NextButton(
          next: course.lessonAfter(lesson.id),
          courseLocation: courseLocation,
        ),
      ],
    );
  }
}

/// Opens the next lesson or quiz. Shows nothing after the last one.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.next, required this.courseLocation});

  final Lesson? next;
  final String courseLocation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = this.next;
    if (next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.lg),
      child: OutlinedButton(
        onPressed: () => context.go(Routes.lesson(courseLocation, next.id)),
        child: Text(next.isQuiz ? l10n.quizOpenNext : l10n.lessonOpenNext),
      ),
    );
  }
}

class _Completed extends StatelessWidget {
  const _Completed();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Tag(
      icon: Icons.check_circle,
      tone: TagTone.primary,
      label: AppLocalizations.of(context).lessonCompleted,
    ),
  );
}

class _LessonBody extends ConsumerStatefulWidget {
  const _LessonBody({
    required this.course,
    required this.videoId,
    required this.lesson,
    required this.courseLocation,
    super.key,
  });

  final Course course;
  final Lesson lesson;
  final String videoId;
  final String courseLocation;

  @override
  ConsumerState<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends ConsumerState<_LessonBody> {
  static const _saveEvery = Duration(seconds: 10);

  final _tracker = WatchTracker();
  // Read once, because `ref` cannot be used in dispose.
  late final _progress = ref.read(progressControllerProvider.notifier);
  late final Timer _timer;
  var _durationSeconds = 0;
  var _wasPlaying = false;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _progress;
    _timer = Timer.periodic(_saveEvery, (_) => _save());
  }

  @override
  void dispose() {
    _timer.cancel();
    _save();
    super.dispose();
  }

  void _onReading(PlayerReading reading) {
    _tracker.update(
      position: reading.position,
      isPlaying: reading.isPlaying,
      rate: reading.rate,
    );
    final duration = reading.duration.floor();
    if (duration > 0 && duration != _durationSeconds) {
      setState(() => _durationSeconds = duration);
    }
    if (reading.isPlaying && !_started && _durationSeconds > 0) {
      _started = true;
      // Starts the server's clock and adds the course to My Learning.
      _send(const []);
    }
    if (_wasPlaying && !reading.isPlaying) _save();
    _wasPlaying = reading.isPlaying;
  }

  void _save() {
    if (_durationSeconds == 0) return;
    final ranges = _tracker.take();
    if (ranges.isNotEmpty) _send(ranges);
  }

  void _send(List<PlayedRange> ranges) => _progress.add(
    widget.lesson.id,
    videoId: widget.videoId,
    ranges: ranges,
    durationSeconds: _durationSeconds,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lesson = widget.lesson;
    final state = ref.watch(progressControllerProvider);
    final progress = state.saved[lesson.id] ?? lesson.progress;
    // Watched here, not only below, so scrolling never clears the answers.
    final quiz = ref.watch(quizControllerProvider(lesson.id)).value;
    return VideoStage(
      videoId: widget.videoId,
      onReading: _onReading,
      children: [
        CourseText(
          lesson.title,
          isArabic: widget.course.isArabic,
          style: theme.textTheme.headlineSmall,
        ),
        YouTubeLogo(videoId: widget.videoId),
        _WatchProgress(
          progress: progress,
          durationSeconds: _durationSeconds,
          hasQuiz: quiz != null,
        ),
        if (state.unsaved.contains(lesson.id)) ...[
          const SizedBox(height: Spacing.sm),
          Text(
            l10n.lessonNotSaved,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        QuizSection(
          lessonId: lesson.id,
          isArabic: widget.course.isArabic,
          progress: progress,
          hasVideo: true,
        ),
        _NextButton(
          next: widget.course.lessonAfter(lesson.id),
          courseLocation: widget.courseLocation,
        ),
      ],
    );
  }
}

class _WatchProgress extends StatelessWidget {
  const _WatchProgress({
    required this.progress,
    required this.durationSeconds,
    required this.hasQuiz,
  });

  final LessonProgress progress;
  final int durationSeconds;
  final bool hasQuiz;

  /// For example 2:05.
  static String _minutes(int seconds) =>
      '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (progress.isCompleted) return const _Completed();
    if (progress.isWatched) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.lessonVideoWatched, style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          Text(l10n.lessonPassQuiz),
        ],
      );
    }
    // The length is unknown until the video starts.
    final percent = durationSeconds == 0
        ? null
        : min(100, progress.watchedSeconds * 100 ~/ durationSeconds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (percent != null) ...[
          Text(l10n.lessonWatched(percent)),
          const SizedBox(height: Spacing.xs),
          LinearProgressIndicator(value: percent / 100),
          const SizedBox(height: Spacing.sm),
        ] else if (progress.watchedSeconds > 0) ...[
          Text(l10n.lessonWatchedTime(_minutes(progress.watchedSeconds))),
          const SizedBox(height: Spacing.sm),
        ],
        Text(
          hasQuiz ? l10n.lessonRuleQuiz : l10n.lessonRule,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
