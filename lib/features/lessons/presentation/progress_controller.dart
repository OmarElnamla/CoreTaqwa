import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../data/pending_progress_store.dart';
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
/// Unsaved progress is also kept on the device, in case the app is closed.
class ProgressController extends Notifier<ProgressState> {
  static const retryDelay = Duration(seconds: 10);

  var _queue = <String, _Pending>{};

  /// Left over from an earlier run. Each waits until its lesson is opened
  /// again, because the video length is needed to send it.
  var _restored = <String, UnsavedLesson>{};
  String? _userId;
  Timer? _retry;
  var _isSending = false;

  @override
  ProgressState build() {
    // Progress belongs to one user: forget it when the user changes.
    _userId = ref.watch(
      authControllerProvider.select((status) => status.userId),
    );
    _queue = {};
    _restored = switch (_userId) {
      final userId? => ref.read(pendingProgressStoreProvider).read(userId),
      null => {},
    };
    _isSending = false;
    ref.onDispose(() => _retry?.cancel());
    return const ProgressState();
  }

  /// Queues played [ranges]. An empty list only marks the lesson as started.
  void add(
    String lessonId, {
    required String videoId,
    required List<PlayedRange> ranges,
    required int durationSeconds,
  }) {
    final restored = _restored.remove(lessonId);
    final pending = _queue.putIfAbsent(lessonId, _Pending.new);
    // Seconds of a video that was replaced do not count for the new one.
    final before = pending.videoId == videoId
        ? pending.ranges
        : restored?.videoId == videoId
        ? restored!.ranges
        : const <PlayedRange>[];
    pending
      ..videoId = videoId
      ..durationSeconds = durationSeconds
      ..ranges = mergeRanges([...before, ...ranges]);
    _keep();
    _send();
  }

  /// Writes what the server does not have yet to the device.
  void _keep() {
    final userId = _userId;
    if (userId == null) return;
    unawaited(
      ref.read(pendingProgressStoreProvider).write(userId, {
        ..._restored,
        for (final MapEntry(key: lessonId, value: pending) in _queue.entries)
          if (pending.sending.isNotEmpty || pending.ranges.isNotEmpty)
            lessonId: (
              videoId: pending.videoId,
              ranges: mergeRanges([...pending.sending, ...pending.ranges]),
            ),
      }),
    );
  }

  /// Records what the server saved about a book.
  void recordBook(String lessonId, LessonProgress progress) {
    state = ProgressState(
      saved: {
        ...state.saved,
        lessonId: progress.updated(
          isCompleted: state.saved[lessonId]?.isCompleted ?? false,
        ),
      },
      unsaved: state.unsaved,
    );
    ref.invalidate(startedCoursesProvider);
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
      pending
        ..sending = ranges
        ..ranges = const [];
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
      pending.sending = const [];
      _keep();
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
  String videoId = '';
  int durationSeconds = 0;
  List<PlayedRange> ranges = const [];

  /// On their way to the server.
  List<PlayedRange> sending = const [];
}
