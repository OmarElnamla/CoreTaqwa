import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_guard.dart';
import '../../courses/domain/course.dart';
import '../domain/watch_tracker.dart';

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => SupabaseProgressRepository(),
);

abstract interface class ProgressRepository {
  /// Adds played ranges and returns the server's total.
  ///
  /// `accepted` is false when more seconds arrive than could have been played
  /// since the last save. Send the same ranges again later.
  ///
  /// Throws an `AppFailure` when it fails.
  Future<({LessonProgress progress, bool accepted})> save({
    required String lessonId,
    required List<PlayedRange> ranges,
    required int durationSeconds,
  });
}

class SupabaseProgressRepository implements ProgressRepository {
  @override
  Future<({LessonProgress progress, bool accepted})> save({
    required String lessonId,
    required List<PlayedRange> ranges,
    required int durationSeconds,
  }) => guardSupabase(() async {
    final row = await Supabase.instance.client
        .rpc<dynamic>(
          'save_watch_progress',
          params: {
            'p_lesson_id': lessonId,
            'p_ranges': [
              for (final range in ranges) [range.start, range.end],
            ],
            'p_duration_seconds': durationSeconds,
          },
        )
        .single();
    return (
      progress: LessonProgress(
        watchedSeconds: row['watched_seconds'] as int,
        isStarted: true,
        isWatched: row['is_watched'] as bool,
        isCompleted: row['completed'] as bool,
      ),
      accepted: row['accepted'] as bool,
    );
  });
}
