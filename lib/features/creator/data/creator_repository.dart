import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/managed_course.dart';

final creatorRepositoryProvider = Provider<CreatorRepository>(
  (ref) => SupabaseCreatorRepository(),
);

/// Every method throws an [AppFailure] when it fails. Changing a course that is
/// locked or belongs to someone else throws a [PermissionFailure].
abstract interface class CreatorRepository {
  /// The user's own courses, last changed first.
  Future<List<OwnCourse>> fetchOwn(
    String userId, {
    required int offset,
    required int limit,
  });

  /// Null when it does not exist, or the user is neither its creator nor an
  /// admin.
  Future<ManagedCourse?> fetchCourse(String id);

  /// Returns the ID of the new course.
  Future<String> createCourse(CourseDetails details);
  Future<void> updateCourse(String id, CourseDetails details);
  Future<void> deleteCourse(String id);

  Future<void> addSection(String courseId, String title);
  Future<void> renameSection(String id, String title);
  Future<void> deleteSection(String id);
  Future<void> reorderSections(String courseId, List<String> ids);

  Future<void> addLesson(String sectionId, LessonDetails details);
  Future<void> updateLesson(String id, LessonDetails details);
  Future<void> deleteLesson(String id);
  Future<void> reorderLessons(String sectionId, List<String> ids);

  /// Replaces the quiz. An empty list removes it.
  Future<void> saveQuiz(String lessonId, List<QuestionDraft> questions);

  /// Returns what is missing. Empty means the course was submitted.
  Future<List<CourseProblem>> submit(String courseId);

  /// Withdraws a submission, or takes a published course back for editing.
  Future<void> returnToDraft(String courseId);
}

class SupabaseCreatorRepository implements CreatorRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<List<OwnCourse>> fetchOwn(
    String userId, {
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('courses')
        .select('id, title, language, status, rejection_reason')
        .eq('creator_id', userId)
        .order('updated_at', ascending: false)
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        OwnCourse(
          id: row['id'] as String,
          title: row['title'] as String,
          isArabic: row['language'] == 'ar',
          status: CourseStatus.fromCode(row['status'] as String),
          rejectionReason: row['rejection_reason'] as String?,
        ),
    ];
  });

  @override
  Future<ManagedCourse?> fetchCourse(String id) => guardSupabase(() async {
    final row = await _client
        .from('courses')
        .select(
          'id, creator_id, title, description, language, status, '
          'rejection_reason, submitted_at, creator:profiles(nickname), '
          'sections(id, title, position, '
          'lessons(id, title, youtube_video_id, pass_percent, position, '
          'questions(type, prompt, position, '
          'answer_choices(id, label, position), answer_keys(choice_id))))',
        )
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : managedCourseFromRow(row);
  });

  @override
  Future<String> createCourse(CourseDetails details) => guardSupabase(() async {
    final row = await _client
        .from('courses')
        .insert(_courseValues(details))
        .select('id')
        .single();
    return row['id'] as String;
  });

  @override
  Future<void> updateCourse(String id, CourseDetails details) =>
      _update('courses', id, _courseValues(details));

  @override
  Future<void> deleteCourse(String id) => _delete('courses', id);

  @override
  Future<void> addSection(String courseId, String title) => guardSupabase(
    () => _client.from('sections').insert({
      'course_id': courseId,
      'title': title.trim(),
    }),
  );

  @override
  Future<void> renameSection(String id, String title) =>
      _update('sections', id, {'title': title.trim()});

  @override
  Future<void> deleteSection(String id) => _delete('sections', id);

  @override
  Future<void> reorderSections(String courseId, List<String> ids) =>
      _call('reorder_sections', {'p_course_id': courseId, 'p_ids': ids});

  @override
  Future<void> addLesson(String sectionId, LessonDetails details) =>
      guardSupabase(
        () => _client.from('lessons').insert({
          'section_id': sectionId,
          ..._lessonValues(details),
        }),
      );

  @override
  Future<void> updateLesson(String id, LessonDetails details) =>
      _update('lessons', id, _lessonValues(details));

  @override
  Future<void> deleteLesson(String id) => _delete('lessons', id);

  @override
  Future<void> reorderLessons(String sectionId, List<String> ids) =>
      _call('reorder_lessons', {'p_section_id': sectionId, 'p_ids': ids});

  @override
  Future<void> saveQuiz(String lessonId, List<QuestionDraft> questions) =>
      _call('save_quiz', {
        'p_lesson_id': lessonId,
        'p_quiz': [
          for (final question in questions)
            {
              'type': question.isTrueFalse ? 'true_false' : 'multiple_choice',
              'prompt': question.prompt.trim(),
              if (!question.isTrueFalse)
                'choices': [
                  for (final choice in question.choices) choice.trim(),
                ],
              'correct': question.correct,
            },
        ],
      });

  @override
  Future<List<CourseProblem>> submit(String courseId) =>
      guardSupabase(() async {
        final problems = await _client.rpc<List<dynamic>>(
          'submit_course',
          params: {'p_course_id': courseId},
        );
        return [
          for (final code in problems) CourseProblem.fromCode(code as String),
        ];
      });

  @override
  Future<void> returnToDraft(String courseId) =>
      _call('return_course_to_draft', {'p_course_id': courseId});

  Map<String, dynamic> _courseValues(CourseDetails details) => {
    'title': details.title.trim(),
    'description': details.description.trim(),
    'language': details.isArabic ? 'ar' : 'en',
  };

  Map<String, dynamic> _lessonValues(LessonDetails details) => {
    'title': details.title.trim(),
    'youtube_video_id': details.videoId,
    'pass_percent': details.passPercent,
  };

  Future<void> _call(String function, Map<String, dynamic> params) =>
      guardSupabase(() => _client.rpc<void>(function, params: params));

  Future<void> _update(String table, String id, Map<String, dynamic> values) =>
      guardSupabase(() async {
        _checkChanged(
          await _client.from(table).update(values).eq('id', id).select('id'),
        );
      });

  Future<void> _delete(String table, String id) => guardSupabase(() async {
    _checkChanged(await _client.from(table).delete().eq('id', id).select('id'));
  });

  /// RLS does not raise an error: it simply changes no rows.
  void _checkChanged(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) throw const PermissionFailure();
  }
}

@visibleForTesting
ManagedCourse managedCourseFromRow(Map<String, dynamic> row) => ManagedCourse(
  id: row['id'] as String,
  creatorId: row['creator_id'] as String,
  creatorNickname:
      (row['creator'] as Map<String, dynamic>?)?['nickname'] as String? ?? '',
  details: CourseDetails(
    title: row['title'] as String,
    description: row['description'] as String,
    isArabic: row['language'] == 'ar',
  ),
  status: CourseStatus.fromCode(row['status'] as String),
  rejectionReason: row['rejection_reason'] as String?,
  submittedAt: row['submitted_at'] as String?,
  sections: [
    for (final section in _ordered(row['sections']))
      ManagedSection(
        id: section['id'] as String,
        title: section['title'] as String,
        lessons: [
          for (final lesson in _ordered(section['lessons']))
            ManagedLesson(
              id: lesson['id'] as String,
              details: LessonDetails(
                title: lesson['title'] as String,
                videoId: lesson['youtube_video_id'] as String,
                passPercent: lesson['pass_percent'] as int,
              ),
              quiz: [
                for (final question in _ordered(lesson['questions']))
                  _question(question),
              ],
            ),
        ],
      ),
  ],
);

QuestionDraft _question(Map<String, dynamic> row) {
  final choices = _ordered(row['answer_choices']);
  final key = row['answer_keys'] as Map<String, dynamic>?;
  final correct = choices.indexWhere(
    (choice) => choice['id'] == key?['choice_id'],
  );
  return QuestionDraft(
    isTrueFalse: row['type'] == 'true_false',
    prompt: row['prompt'] as String,
    choices: [for (final choice in choices) choice['label'] as String],
    correct: correct < 0 ? null : correct,
  );
}

List<Map<String, dynamic>> _ordered(Object? rows) =>
    (rows! as List<dynamic>).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
