import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/supabase_guard.dart';
import '../../../core/files/course_file.dart';
import '../../../core/files/reading_time.dart';
import '../../../core/widgets/account_badge.dart';
import '../domain/course.dart';
import '../domain/course_intro.dart';

final courseRepositoryProvider = Provider<CourseRepository>(
  (ref) => SupabaseCourseRepository(),
);

/// Every method throws an `AppFailure` when it fails.
abstract interface class CourseRepository {
  /// Open courses: the newest first, or the best match for a search.
  Future<List<CourseSummary>> fetchPublished(
    CourseFilter filter, {
    required int offset,
    required int limit,
  });

  /// The newest open courses of the person with [nickname].
  Future<List<CourseSummary>> fetchCoursesOf(String nickname);

  /// Null when the course does not exist or is not published.
  Future<Course?> fetchCourse(String id);

  /// Courses the user has started, most recent activity first.
  Future<List<StartedCourse>> fetchStarted();

  /// At most 5 open courses that many registered learners started lately,
  /// or none when fewer than 2 qualify (FR-57).
  Future<List<CourseSummary>> fetchTrending();
}

class SupabaseCourseRepository implements CourseRepository {
  SupabaseClient get _client => Supabase.instance.client;

  /// The view, and a column that the server computes.
  static const _card = '*, creator_badge';

  @override
  Future<List<CourseSummary>> fetchPublished(
    CourseFilter filter, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final language = switch (filter.isArabic) {
      true => 'ar',
      false => 'en',
      null => null,
    };
    final List<Map<String, dynamic>> rows;
    if (filter.query.trim().isEmpty) {
      var cards = _client.from('course_cards').select(_card);
      if (language != null) cards = cards.eq('language', language);
      if (filter.length?.minMinutes case final min?) {
        cards = cards.gte('estimated_minutes', min);
      }
      if (filter.length?.maxMinutes case final max?) {
        cards = cards.lt('estimated_minutes', max);
      }
      rows = await cards
          .order('published_at', ascending: false)
          .order('id', ascending: true)
          .range(offset, offset + limit - 1);
    } else {
      rows = await _client
          .rpc<List<Map<String, dynamic>>>(
            'search_courses',
            params: {
              'p_query': filter.query,
              'p_language': language,
              'p_offset': offset,
              'p_limit': limit,
              'p_min_minutes': filter.length?.minMinutes,
              'p_max_minutes': filter.length?.maxMinutes,
            },
          )
          .select(_card);
    }
    return [for (final row in rows) _summary(row)];
  });

  @override
  Future<List<CourseSummary>> fetchCoursesOf(String nickname) =>
      guardSupabase(() async {
        final rows = await _client
            .from('course_cards')
            .select(_card)
            // A nickname belongs to one person only.
            .eq('creator_nickname', nickname)
            .order('published_at', ascending: false)
            .limit(50);
        return [for (final row in rows) _summary(row)];
      });

  @override
  Future<List<CourseSummary>> fetchTrending() => guardSupabase(() async {
    final rows = await _client
        .rpc<List<Map<String, dynamic>>>('get_trending_courses')
        .select(_card);
    return [for (final row in rows) _summary(row)];
  });

  CourseSummary _summary(Map<String, dynamic> row) => CourseSummary(
    id: row['id'] as String,
    title: row['title'] as String,
    isArabic: row['language'] == 'ar',
    creatorNickname: row['creator_nickname'] as String? ?? '',
    creatorBadge: AccountBadge.fromCode(row['creator_badge']),
    lessonCount: row['lesson_count'] as int,
    quizCount: row['quiz_count'] as int,
    coverVideoId: row['cover_video_id'] as String?,
    opensAt: _time(row['opens_at']),
    closesAt: _time(row['closes_at']),
    minutes: row['estimated_minutes'] as int?,
  );

  @override
  Future<Course?> fetchCourse(String id) => guardSupabase(() async {
    // One request that joins the tables. RLS limits progress to the user's own.
    final row = await _client
        .from('courses')
        .select(
          'id, title, description, language, creator_id, '
          'trailer_video_id, opens_at:upcoming_at, closes_at, estimated_minutes, '
          'has_group, hidden_items, group:course_groups(link), '
          'creator:profiles!courses_creator_id_fkey(nickname), '
          'entrance_questions(id), entrance_passes(user_id), '
          'intro:course_intros(color, tagline, audience, outcomes, cover_path), '
          'sections(title, position, lessons(id, title, youtube_video_id, '
          'is_book, is_media, due_at, position, '
          'read_minutes_from, read_minutes_to, '
          'lesson_files(id, kind, title, drive_id, path, is_audio, created_at), '
          'lesson_progress(watched_seconds, watched_at, completed_at, '
          'pages_read, page_count, last_page)))',
        )
        .eq('id', id)
        .eq('status', 'published')
        .maybeSingle();
    if (row == null) return null;
    // Also people who started before the exam was added, the creator and
    // admins may open the lessons. Only the server knows all of them.
    final mayAsk =
        _hasRows(row['entrance_questions']) &&
        !_hasRows(row['entrance_passes']);
    final hasEntered =
        !mayAsk ||
        await _client.rpc<bool>(
          'has_entered_course',
          params: {'p_course_id': id},
        );
    return courseFromRow({...row, 'has_entered': hasEntered});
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
          opensAt: _time(row['opens_at']),
          closesAt: _time(row['closes_at']),
          isClosed: row['is_closed'] as bool,
        ),
    ];
  });
}

bool _hasRows(Object? rows) => (rows as List<dynamic>? ?? const []).isNotEmpty;

@visibleForTesting
Course courseFromRow(Map<String, dynamic> row) => Course(
  id: row['id'] as String,
  title: row['title'] as String,
  description: row['description'] as String,
  isArabic: row['language'] == 'ar',
  creatorId: row['creator_id'] as String,
  creatorNickname:
      (row['creator'] as Map<String, dynamic>?)?['nickname'] as String? ?? '',
  trailerVideoId: row['trailer_video_id'] as String?,
  opensAt: _time(row['opens_at']),
  closesAt: _time(row['closes_at']),
  minutes: row['estimated_minutes'] as int?,
  hasGroup: row['has_group'] as bool? ?? false,
  // The server hides the link from guests.
  groupLink: (row['group'] as Map<String, dynamic>?)?['link'] as String?,
  hasEntranceExam: _hasRows(row['entrance_questions']),
  // RLS limits passes to the user's own.
  hasEntered: row['has_entered'] as bool? ?? _hasRows(row['entrance_passes']),
  hiddenCount: row['hidden_items'] as int? ?? 0,
  intro: switch (row['intro']) {
    final Map<String, dynamic> intro => CourseIntro.fromRow(intro),
    _ => null,
  },
  sections: [
    for (final section in _ordered(row['sections']))
      Section(
        title: section['title'] as String,
        // The creator and admins could read them, but see what learners see.
        lessons: [
          if (row['opens_at'] == null &&
              (!_hasRows(row['entrance_questions']) ||
                  (row['has_entered'] as bool? ??
                      _hasRows(row['entrance_passes']))))
            for (final lesson in _ordered(section['lessons']))
              Lesson(
                id: lesson['id'] as String,
                title: lesson['title'] as String,
                videoId: lesson['youtube_video_id'] as String?,
                isBook: lesson['is_book'] as bool? ?? false,
                isMedia: lesson['is_media'] as bool? ?? false,
                files: filesFromRows(lesson['lesson_files']),
                dueAt: _time(lesson['due_at']),
                readingTime: readingTimeFrom(lesson),
                progress: _progress(lesson['lesson_progress'] as List<dynamic>),
              ),
        ],
      ),
  ],
);

/// The files of a lesson, the oldest first.
List<CourseFile> filesFromRows(Object? rows) {
  final sorted =
      (rows as List<dynamic>? ?? const []).cast<Map<String, dynamic>>().toList()
        ..sort(
          (a, b) =>
              (a['created_at'] as String).compareTo(b['created_at'] as String),
        );
  return [for (final row in sorted) CourseFile.fromRow(row)];
}

DateTime? _time(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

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
    pagesRead: row['pages_read'] as int? ?? 0,
    pageCount: row['page_count'] as int?,
    lastPage: row['last_page'] as int?,
  );
}
