import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../quizzes/domain/quiz.dart';
import '../domain/study.dart';

final studyRepositoryProvider = Provider<StudyRepository>(
  (ref) => SupabaseStudyRepository(),
);

/// Practice, notes, the streak and the days for reminders. Everything here is
/// only for the user. Every method throws an [AppFailure] when it fails.
abstract interface class StudyRepository {
  /// Days end at midnight on the clock of this phone.
  Future<Streak> fetchStreak();

  /// Questions whose latest answer was wrong, the newest first.
  Future<List<Mistake>> fetchMistakes();

  /// Whether the choice is right. A right one takes the question off the list.
  Future<bool> practise(String questionId, String choiceId);

  /// Null when there is no note.
  Future<String?> fetchNote(String lessonId);

  /// An empty text removes the note.
  Future<void> saveNote(String lessonId, String body);

  /// The latest first.
  Future<List<LessonNote>> fetchNotes({
    required int offset,
    required int limit,
  });

  /// Unfinished items with a day in the future, the nearest first.
  Future<List<DueItem>> fetchDue();
}

class SupabaseStudyRepository implements StudyRepository {
  SupabaseClient get _client => Supabase.instance.client;

  static const _maxMistakes = 30;

  @override
  Future<Streak> fetchStreak() => guardSupabase(() async {
    final row = await _client
        .rpc<dynamic>(
          'get_my_streak',
          params: {'p_offset_minutes': DateTime.now().timeZoneOffset.inMinutes},
        )
        .single();
    return (days: row['days'] as int, isToday: row['is_today'] as bool);
  });

  @override
  Future<List<Mistake>> fetchMistakes() => guardSupabase(() async {
    // RLS leaves out questions of lessons that are not available any more.
    final rows = await _client
        .from('question_results')
        .select(
          'questions!inner(id, prompt, answer_choices(id, label, position), '
          'lessons!inner(title, sections!inner('
          'courses!inner(title, language))))',
        )
        .eq('last_right', false)
        .order('answered_at', ascending: false)
        .limit(_maxMistakes);
    return [for (final row in rows) mistakeFromRow(row)];
  });

  @override
  Future<bool> practise(String questionId, String choiceId) =>
      guardSupabase(() async {
        try {
          return await _client.rpc<bool>(
            'practice_question',
            params: {'p_question_id': questionId, 'p_choice_id': choiceId},
          );
        } on PostgrestException catch (error) {
          // The creator changed the quiz or took the course back.
          if (error.code != '42501' && error.code != '22023') rethrow;
          throw const ValidationFailure(ValidationReason.quizChanged);
        }
      });

  @override
  Future<String?> fetchNote(String lessonId) => guardSupabase(() async {
    final row = await _client
        .from('lesson_notes')
        .select('body')
        .eq('lesson_id', lessonId)
        .maybeSingle();
    return row?['body'] as String?;
  });

  @override
  Future<void> saveNote(String lessonId, String body) => guardSupabase(
    () => _client.rpc<void>(
      'save_note',
      params: {'p_lesson_id': lessonId, 'p_body': body},
    ),
  );

  @override
  Future<List<LessonNote>> fetchNotes({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('lesson_notes')
        .select(
          'lesson_id, body, '
          'lessons(title, sections(courses(id, title, language)))',
        )
        .order('updated_at', ascending: false)
        .order('lesson_id', ascending: true)
        .range(offset, offset + limit - 1);
    return [for (final row in rows) noteFromRow(row)];
  });

  @override
  Future<List<DueItem>> fetchDue() => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>('get_my_due_items');
    return [
      for (final row in rows.cast<Map<String, dynamic>>())
        DueItem(
          lessonId: row['lesson_id'] as String,
          lessonTitle: row['lesson_title'] as String,
          courseTitle: row['course_title'] as String,
          dueAt: DateTime.parse(row['due_at'] as String),
        ),
    ];
  });
}

Mistake mistakeFromRow(Map<String, dynamic> row) {
  final question = row['questions'] as Map<String, dynamic>;
  final lesson = question['lessons'] as Map<String, dynamic>;
  final section = lesson['sections'] as Map<String, dynamic>;
  final course = section['courses'] as Map<String, dynamic>;
  final choices =
      (question['answer_choices'] as List<dynamic>).cast<Map<String, dynamic>>()
        ..sort(
          (a, b) => (a['position'] as int).compareTo(b['position'] as int),
        );
  return Mistake(
    question: Question(
      id: question['id'] as String,
      prompt: question['prompt'] as String,
      choices: [
        for (final choice in choices)
          AnswerChoice(
            id: choice['id'] as String,
            label: choice['label'] as String,
          ),
      ],
    ),
    lessonTitle: lesson['title'] as String,
    courseTitle: course['title'] as String,
    isArabic: course['language'] == 'ar',
  );
}

LessonNote noteFromRow(Map<String, dynamic> row) {
  final lesson = row['lessons'] as Map<String, dynamic>?;
  final section = lesson?['sections'] as Map<String, dynamic>?;
  final course = section?['courses'] as Map<String, dynamic>?;
  return LessonNote(
    lessonId: row['lesson_id'] as String,
    body: row['body'] as String,
    lessonTitle: course == null ? null : lesson!['title'] as String,
    courseId: course?['id'] as String?,
    courseTitle: course?['title'] as String?,
    isArabic: course?['language'] == 'ar',
  );
}
