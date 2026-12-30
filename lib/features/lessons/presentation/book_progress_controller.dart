import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../study/presentation/study_providers.dart';
import '../data/progress_repository.dart';
import 'progress_controller.dart';

/// Lessons whose pages could not be saved yet.
final bookProgressControllerProvider =
    NotifierProvider<BookProgressController, Set<String>>(
      BookProgressController.new,
    );

typedef _Pages = ({Set<int> read, int last, int count});

/// Sends the pages that were read to the server and retries until they arrive.
/// Like the progress of videos it lives as long as the app.
class BookProgressController extends Notifier<Set<String>> {
  static const retryDelay = Duration(seconds: 10);

  var _queue = <String, _Pages>{};
  Timer? _retry;
  var _isSending = false;

  @override
  Set<String> build() {
    // Progress belongs to one user: forget it when the user changes.
    ref.watch(authControllerProvider.select((status) => status.userId));
    _queue = {};
    _isSending = false;
    ref.onDispose(() => _retry?.cancel());
    return const {};
  }

  /// No [pages] only remembers where the reader is.
  void add(
    String lessonId, {
    required Set<int> pages,
    required int lastPage,
    required int pageCount,
  }) {
    final before = _queue[lessonId];
    _queue[lessonId] = (
      read: {...?before?.read, ...pages},
      last: lastPage,
      count: pageCount,
    );
    if (!_isSending) unawaited(_send());
  }

  Future<void> _send() async {
    _isSending = true;
    _retry?.cancel();
    final queue = _queue;
    var failed = false;
    while (queue.isNotEmpty && !failed) {
      final lessonId = queue.keys.first;
      final pages = queue.remove(lessonId)!;
      try {
        final progress = await ref
            .read(progressRepositoryProvider)
            .saveBook(
              lessonId: lessonId,
              pages: pages.read,
              lastPage: pages.last,
              pageCount: pages.count,
            );
        if (!identical(queue, _queue)) return; // The user changed.
        ref
            .read(progressControllerProvider.notifier)
            .recordBook(lessonId, progress);
        ref.invalidate(streakProvider);
        state = {...state}..remove(lessonId);
      } on PermissionFailure {
        // The course is no longer available, so there is nothing to retry.
        if (!identical(queue, _queue)) return;
        state = {...state}..remove(lessonId);
      } on AppFailure {
        if (!identical(queue, _queue)) return;
        failed = true;
        final newer = queue[lessonId];
        queue[lessonId] = (
          read: {...pages.read, ...?newer?.read},
          last: newer?.last ?? pages.last,
          count: newer?.count ?? pages.count,
        );
        state = {...state, lessonId};
      }
    }
    _isSending = false;
    if (failed) _retry = Timer(retryDelay, () => unawaited(_send()));
  }
}
