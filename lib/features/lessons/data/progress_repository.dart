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

  /// Adds pages of a book that were read, and remembers where the reader is.
  Future<LessonProgress> saveBook({
    required String lessonId,
    required Set<int> pages,
    required int lastPage,
    required int pageCount,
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

  @override
  Future<LessonProgress> saveBook({
    required String lessonId,
    required Set<int> pages,
    required int lastPage,
    required int pageCount,
  }) => guardSupabase(() async {
    final row = await Supabase.instance.client
        .rpc<dynamic>(
          'save_book_progress',
          params: {
            'p_lesson_id': lessonId,
            'p_pages': pages.toList(),
            'p_last_page': lastPage,
            'p_page_count': pageCount,
          },
        )
        .single();
    final read = row['pages_read'] as int;
    return LessonProgress(
      isStarted: true,
      isWatched: read * 10 >= pageCount * 9,
      isCompleted: row['completed'] as bool,
      pagesRead: read,
      pageCount: pageCount,
      lastPage: lastPage,
    );
  });
}
