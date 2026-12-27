import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../../quizzes/presentation/quiz_controller.dart';
import '../domain/watch_tracker.dart';
import 'lesson_player.dart';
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
      appBar: AppBar(title: Text(l10n.lessonTitle)),
      body: switch (value) {
        AsyncValue(hasValue: true) =>
          course == null || lesson == null
              ? MessageView(
                  icon: Icons.visibility_off_outlined,
                  message: l10n.courseUnavailable,
                )
              : _LessonBody(
                  // A new lesson starts with a new player and tracker.
                  key: ValueKey(lessonId),
                  course: course,
                  lesson: lesson,
                  courseLocation: courseLocation,
                ),
        AsyncValue(hasError: true, isLoading: false) => ErrorView(
          error: value.error!,
          onRetry: () => ref.invalidate(courseProvider(courseId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _LessonBody extends ConsumerStatefulWidget {
  const _LessonBody({
    required this.course,
    required this.lesson,
    required this.courseLocation,
    super.key,
  });

  final Course course;
  final Lesson lesson;
  final String courseLocation;

  @override
  ConsumerState<_LessonBody> createState() => _LessonBodyState();
}

class _LessonBodyState extends ConsumerState<_LessonBody> {
  static const _saveEvery = Duration(seconds: 10);

  /// YouTube requires the player to be at least this big.
  static const _minPlayerHeight = 200.0;

  final _tracker = WatchTracker();
  // Read once, because `ref` cannot be used in dispose.
  late final _progress = ref.read(progressControllerProvider.notifier);
  late final Timer _timer;
  var _durationSeconds = 0;
  var _wasPlaying = false;
  var _started = false;
  var _playerAttempt = 0;
  PlayerProblem? _problem;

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
    if (reading.isPlaying && _problem != null) setState(() => _problem = null);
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
    videoId: widget.lesson.videoId,
    ranges: ranges,
    durationSeconds: _durationSeconds,
  );

  void _onProblem(PlayerProblem problem) {
    if (mounted && problem != _problem) setState(() => _problem = problem);
  }

  void _retryPlayer() => setState(() {
    _problem = null;
    _playerAttempt++;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lesson = widget.lesson;
    final state = ref.watch(progressControllerProvider);
    final progress = state.saved[lesson.id] ?? lesson.progress;
    // Watched here, not only below, so scrolling never clears the answers.
    final quiz = ref.watch(quizControllerProvider(lesson.id)).value;
    final next = widget.course.lessonAfter(lesson.id);
    return LayoutBuilder(
      builder: (context, constraints) {
        final playerHeight = max(
          _minPlayerHeight,
          min(constraints.maxWidth * 9 / 16, constraints.maxHeight * 0.6),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Nothing may be drawn over the player, so messages go below it.
            SizedBox(
              height: playerHeight,
              child: ref.watch(lessonPlayerBuilderProvider)(
                key: ValueKey(_playerAttempt),
                videoId: lesson.videoId,
                onReading: _onReading,
                onProblem: _onProblem,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Spacing.md),
                children: [
                  if (_problem case final problem?) ...[
                    _ProblemNotice(problem: problem, onRetry: _retryPlayer),
                    const SizedBox(height: Spacing.md),
                  ],
                  CourseText(
                    lesson.title,
                    isArabic: widget.course.isArabic,
                    style: theme.textTheme.titleLarge,
                  ),
                  YouTubeLogo(videoId: lesson.videoId),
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
                  ),
                  if (next != null) ...[
                    const SizedBox(height: Spacing.lg),
                    OutlinedButton(
                      onPressed: () => context.go(
                        Routes.lesson(widget.courseLocation, next.id),
                      ),
                      child: Text(l10n.lessonOpenNext),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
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
    if (progress.isCompleted) {
      return Row(
        children: [
          Icon(Icons.check_circle, color: theme.colorScheme.primary),
          const SizedBox(width: Spacing.sm),
          Text(l10n.lessonCompleted, style: theme.textTheme.titleMedium),
        ],
      );
    }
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

class _ProblemNotice extends StatelessWidget {
  const _ProblemNotice({required this.problem, required this.onRetry});

  final PlayerProblem problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final (icon, message) = switch (problem) {
      PlayerProblem.unavailable => (
        Icons.videocam_off_outlined,
        l10n.lessonVideoUnavailable,
      ),
      PlayerProblem.notLoaded => (
        Icons.cloud_off_outlined,
        l10n.lessonVideoNotLoaded,
      ),
    };
    return Card(
      margin: EdgeInsets.zero,
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.onErrorContainer),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ],
            ),
            if (problem == PlayerProblem.notLoaded)
              TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
          ],
        ),
      ),
    );
  }
}
