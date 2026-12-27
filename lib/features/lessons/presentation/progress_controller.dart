import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../data/progress_repository.dart';
import '../domain/watch_tracker.dart';

final progressControllerProvider =
    NotifierProvider<ProgressController, ProgressState>(ProgressController.new);

class ProgressState {
  const ProgressState({this.saved = const {}, this.unsaved = const {}});

  /// The newest server totals from this session, by lesson ID.
  final Map<String, LessonProgress> saved;

  /// Lessons whose last save failed and will be tried again.
  final Set<String> unsaved;
}

/// Sends watch progress to the server and retries until it arrives.
///
/// It lives as long as the app, so leaving a lesson does not lose anything.
class ProgressController extends Notifier<ProgressState> {
  static const retryDelay = Duration(seconds: 10);

  var _queue = <String, _Pending>{};
  Timer? _retry;
  var _isSending = false;

  @override
  ProgressState build() {
    // Progress belongs to one user: forget it when the user changes.
    ref.watch(authControllerProvider.select((status) => status.userId));
    _queue = {};
    _isSending = false;
    ref.onDispose(() => _retry?.cancel());
    return const ProgressState();
  }

  /// Queues played [ranges]. An empty list only marks the lesson as started.
  void add(
    String lessonId, {
    required List<PlayedRange> ranges,
    required int durationSeconds,
  }) {
    _queue.putIfAbsent(lessonId, _Pending.new)
      ..durationSeconds = durationSeconds
      ..ranges = mergeRanges([...?_queue[lessonId]?.ranges, ...ranges]);
    _send();
  }

  /// Records a graded quiz, which may have completed the lesson.
  ///
  /// [shown] is used when nothing was saved in this session yet.
  void recordQuiz(
    String lessonId, {
    required LessonProgress shown,
    required bool isCompleted,
  }) {
    final progress = state.saved[lessonId] ?? shown;
    state = ProgressState(
      saved: {
        ...state.saved,
        lessonId: progress.updated(isCompleted: isCompleted),
      },
      unsaved: state.unsaved,
    );
    ref.invalidate(startedCoursesProvider);
  }

  void _send() {
    if (_isSending) return;
    _isSending = true;
    _retry?.cancel();
    unawaited(_sendQueue());
  }

  Future<void> _sendQueue() async {
    final queue = _queue;
    var wait = false;
    // Progress added while a save was running goes out right after it.
    while (queue.isNotEmpty && !wait) {
      wait = await _sendOnce(queue);
      if (!identical(queue, _queue)) return; // The user changed.
    }
    _isSending = false;
    if (wait) _retry = Timer(retryDelay, _send);
  }

  /// Sends every queued lesson once. Returns true if some must wait.
  Future<bool> _sendOnce(Map<String, _Pending> queue) async {
    var wait = false;
    for (final MapEntry(key: lessonId, value: pending)
        in queue.entries.toList()) {
      final ranges = pending.ranges;
      pending.ranges = const [];
      var failed = false;
      LessonProgress? progress;
      try {
        final result = await ref
            .read(progressRepositoryProvider)
            .save(
              lessonId: lessonId,
              ranges: ranges,
              durationSeconds: pending.durationSeconds,
            );
        // The quiz may have completed the lesson while this was on its way.
        progress = result.progress.updated(
          isCompleted: state.saved[lessonId]?.isCompleted ?? false,
        );
        if (result.accepted) {
          if (pending.ranges.isEmpty) queue.remove(lessonId);
        } else {
          wait = true;
          pending.ranges = mergeRanges([...ranges, ...pending.ranges]);
        }
      } on PermissionFailure {
        // The course is no longer available, so there is nothing to retry.
        queue.remove(lessonId);
      } on AppFailure {
        failed = true;
        wait = true;
        pending.ranges = mergeRanges([...ranges, ...pending.ranges]);
      }
      if (!identical(queue, _queue)) return false; // The user changed.
      state = ProgressState(
        saved: {...state.saved, lessonId: ?progress},
        unsaved: failed
            ? {...state.unsaved, lessonId}
            : ({...state.unsaved}..remove(lessonId)),
      );
      if (progress != null) ref.invalidate(startedCoursesProvider);
    }
    return wait;
  }
}

class _Pending {
  int durationSeconds = 0;
  List<PlayedRange> ranges = const [];
}
