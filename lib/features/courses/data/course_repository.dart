import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_guard.dart';
import '../domain/course.dart';

final courseRepositoryProvider = Provider<CourseRepository>(
  (ref) => SupabaseCourseRepository(),
);

/// Every method throws an `AppFailure` when it fails.
abstract interface class CourseRepository {
  /// Published courses, newest first.
  Future<List<CourseSummary>> fetchPublished({
    required int offset,
    required int limit,
  });

  /// Null when the course does not exist or is not published.
  Future<Course?> fetchCourse(String id);

  /// Courses the user has started, most recent activity first.
  Future<List<StartedCourse>> fetchStarted();
}

class SupabaseCourseRepository implements CourseRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<List<CourseSummary>> fetchPublished({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('course_cards')
        .select()
        .order('published_at', ascending: false)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        CourseSummary(
          id: row['id'] as String,
          title: row['title'] as String,
          isArabic: row['language'] == 'ar',
          creatorNickname: row['creator_nickname'] as String? ?? '',
          lessonCount: row['lesson_count'] as int,
          coverVideoId: row['cover_video_id'] as String?,
        ),
    ];
  });

  @override
  Future<Course?> fetchCourse(String id) => guardSupabase(() async {
    // One request that joins the tables. RLS limits progress to the user's own.
    final row = await _client
        .from('courses')
        .select(
          'id, title, description, language, creator_id, '
          'creator:profiles(nickname), '
          'sections(title, position, lessons(id, title, youtube_video_id, '
          'position, lesson_progress(watched_seconds, watched_at, completed_at)))',
        )
        .eq('id', id)
        .eq('status', 'published')
        .maybeSingle();
    return row == null ? null : courseFromRow(row);
  });

  @override
  Future<List<StartedCourse>> fetchStarted() => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>('get_my_learning');
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        StartedCourse(
          id: row['course_id'] as String,
          title: row['title'] as String?,
          isArabic: row['language'] == 'ar',
          coverVideoId: row['cover_video_id'] as String?,
          lessonCount: row['lesson_count'] as int,
          completedCount: row['completed_count'] as int,
        ),
    ];
  });
}

@visibleForTesting
Course courseFromRow(Map<String, dynamic> row) => Course(
  id: row['id'] as String,
  title: row['title'] as String,
  description: row['description'] as String,
  isArabic: row['language'] == 'ar',
  creatorId: row['creator_id'] as String,
  creatorNickname:
      (row['creator'] as Map<String, dynamic>?)?['nickname'] as String? ?? '',
  sections: [
    for (final section in _ordered(row['sections']))
      Section(
        title: section['title'] as String,
        lessons: [
          for (final lesson in _ordered(section['lessons']))
            Lesson(
              id: lesson['id'] as String,
              title: lesson['title'] as String,
              videoId: lesson['youtube_video_id'] as String,
              progress: _progress(lesson['lesson_progress'] as List<dynamic>),
            ),
        ],
      ),
  ],
);

List<Map<String, dynamic>> _ordered(Object? rows) =>
    (rows! as List<dynamic>).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));

LessonProgress _progress(List<dynamic> rows) {
  if (rows.isEmpty) return const LessonProgress();
  final row = rows.first as Map<String, dynamic>;
  return LessonProgress(
    watchedSeconds: row['watched_seconds'] as int,
    isStarted: true,
    isWatched: row['watched_at'] != null,
    isCompleted: row['completed_at'] != null,
  );
}
