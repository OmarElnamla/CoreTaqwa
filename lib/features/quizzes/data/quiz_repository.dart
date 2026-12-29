import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/quiz.dart';

final quizRepositoryProvider = Provider<QuizRepository>(
  (ref) => SupabaseQuizRepository(),
);

/// Every method throws an `AppFailure` when it fails.
abstract interface class QuizRepository {
  /// Null when the lesson has no quiz.
  Future<Quiz?> fetchQuiz(String lessonId);

  /// Grades [answers], which map each question ID to the chosen choice ID, or
  /// to the typed text.
  /// Fails with [ValidationReason.attemptWaiting] if an attempt waits already.
  /// Fails with [ValidationReason.attemptUsed] if only one was allowed.
  /// Fails with [ValidationReason.quizChanged] if the quiz was edited, with
  /// [ValidationReason.courseUnavailable] if the course closed, and with
  /// [ValidationReason.tooManyAttempts] after 30 attempts in an hour.
  Future<QuizResult> submit({
    required String lessonId,
    required Map<String, String> answers,
  });
}

class SupabaseQuizRepository implements QuizRepository {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<Quiz?> fetchQuiz(String lessonId) => guardSupabase(() async {
    if (entranceCourseId(lessonId) case final courseId?) {
      // RLS limits passes to the user's own.
      final row = await _client
          .from('courses')
          .select(
            'entrance_pass_percent, '
            'questions:entrance_questions(id, type, prompt, position, '
            'answer_choices:entrance_choices(id, label, position)), '
            'passed:entrance_passes(user_id)',
          )
          .eq('id', courseId)
          .maybeSingle();
      if (row == null) return null;
      final hasTyped = (row['questions'] as List<dynamic>).any(
        (question) => (question as Map<String, dynamic>)['type'] == 'typed',
      );
      final attempts = hasTyped
          ? await _client.rpc<List<dynamic>>(
              'get_my_entrance',
              params: {'p_course_id': courseId},
            )
          : const <dynamic>[];
      return quizFromRow({
        ...row,
        'pass_percent': row['entrance_pass_percent'],
        'latest': const <dynamic>[],
      })?.withAttempt(entranceAttempt(attempts));
    }
    // RLS limits attempts to the user's own. One passed attempt is enough.
    final row = await _client
        .from('lessons')
        .select(
          'pass_percent, single_attempt, '
          'questions(id, type, prompt, position, '
          'answer_choices(id, label, position)), '
          'passed:quiz_attempts(id), '
          'latest:quiz_attempts(score_percent, passed, '
          'attempt_answers(position, prompt, answer, is_right))',
        )
        .eq('id', lessonId)
        .eq('passed.passed', true)
        .limit(1, referencedTable: 'passed')
        .order('created_at', referencedTable: 'latest', ascending: false)
        .limit(1, referencedTable: 'latest')
        .maybeSingle();
    return row == null ? null : quizFromRow(row);
  });

  @override
  Future<QuizResult> submit({
    required String lessonId,
    required Map<String, String> answers,
  }) => guardSupabase(() async {
    final courseId = entranceCourseId(lessonId);
    final Map<String, dynamic> row;
    try {
      row = await _client
          .rpc<dynamic>(
            courseId == null ? 'submit_quiz' : 'submit_entrance_exam',
            params: courseId == null
                ? {'p_lesson_id': lessonId, 'p_answers': answers}
                : {'p_course_id': courseId, 'p_answers': answers},
          )
          .single();
    } on PostgrestException catch (error) {
      throw switch (error.code) {
        // The app always answers every question it loaded, so the quiz itself
        // must be different now.
        '22023' => const ValidationFailure(ValidationReason.quizChanged),
        '42501' => const ValidationFailure(ValidationReason.courseUnavailable),
        'CT004' => const ValidationFailure(ValidationReason.attemptWaiting),
        'CT007' => const ValidationFailure(ValidationReason.attemptUsed),
        'CT002' => const ValidationFailure(ValidationReason.tooManyAttempts),
        _ => error,
      };
    }
    if (courseId != null) {
      // An entrance exam gives only the score.
      return QuizResult(
        isWaiting: row['passed'] == null,
        scorePercent: row['score'] as int? ?? 0,
        isPassed: row['passed'] as bool? ?? false,
        isLessonCompleted: false,
        isRight: const {},
      );
    }
    return QuizResult(
      isWaiting: row['passed'] == null,
      scorePercent: row['score_percent'] as int? ?? 0,
      isPassed: row['passed'] as bool? ?? false,
      isLessonCompleted: row['completed'] as bool,
      isRight: {
        for (final MapEntry(:key, :value)
            in (row['results'] as Map<String, dynamic>).entries)
          if (value is bool) key: value,
      },
    );
  });
}

@visibleForTesting
Quiz? quizFromRow(Map<String, dynamic> row) {
  final questions = _ordered(row['questions']);
  if (questions.isEmpty) return null;
  final isSingleAttempt = row['single_attempt'] as bool? ?? false;
  return Quiz(
    passPercent: row['pass_percent'] as int,
    isSingleAttempt: isSingleAttempt,
    isPassed: (row['passed'] as List<dynamic>).isNotEmpty,
    attempt: _attempt(
      row['latest'] as List<dynamic>,
      isSingleAttempt: isSingleAttempt,
    ),
    questions: [
      for (final question in questions)
        Question(
          id: question['id'] as String,
          prompt: question['prompt'] as String,
          isTyped: question['type'] == 'typed',
          choices: [
            for (final choice in _ordered(question['answer_choices']))
              AnswerChoice(
                id: choice['id'] as String,
                label: choice['label'] as String,
              ),
          ],
        ),
    ],
  );
}

/// The newest attempt at an entrance exam. The server does not say which
/// answers were right.
@visibleForTesting
TypedAttempt? entranceAttempt(List<dynamic> rows) {
  if (rows.isEmpty) return null;
  final row = rows.first as Map<String, dynamic>;
  return TypedAttempt(
    scorePercent: row['score'] as int?,
    isPassed: row['passed'] as bool? ?? false,
    answers: const [],
  );
}

/// An attempt without typed answers can be repeated, so it only matters when it
/// was the only one allowed.
TypedAttempt? _attempt(List<dynamic> rows, {required bool isSingleAttempt}) {
  if (rows.isEmpty) return null;
  final row = rows.first as Map<String, dynamic>;
  final answers = _ordered(row['attempt_answers']);
  if (answers.isEmpty && !isSingleAttempt) return null;
  return TypedAttempt(
    scorePercent: row['score_percent'] as int?,
    isPassed: row['passed'] as bool? ?? false,
    answers: [
      for (final answer in answers)
        GivenAnswer(
          prompt: answer['prompt'] as String,
          text: answer['answer'] as String,
          isRight: answer['is_right'] as bool?,
        ),
    ],
  );
}

List<Map<String, dynamic>> _ordered(Object? rows) =>
    (rows! as List<dynamic>).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
