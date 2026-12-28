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

  /// Grades [answers], which map each question ID to the chosen choice ID.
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
    // RLS limits attempts to the user's own. One passed attempt is enough.
    final row = await _client
        .from('lessons')
        .select(
          'pass_percent, '
          'questions(id, prompt, position, answer_choices(id, label, position)), '
          'quiz_attempts(id)',
        )
        .eq('id', lessonId)
        .eq('quiz_attempts.passed', true)
        .limit(1, referencedTable: 'quiz_attempts')
        .maybeSingle();
    return row == null ? null : quizFromRow(row);
  });

  @override
  Future<QuizResult> submit({
    required String lessonId,
    required Map<String, String> answers,
  }) => guardSupabase(() async {
    final Map<String, dynamic> row;
    try {
      row = await _client
          .rpc<dynamic>(
            'submit_quiz',
            params: {'p_lesson_id': lessonId, 'p_answers': answers},
          )
          .single();
    } on PostgrestException catch (error) {
      throw switch (error.code) {
        // The app always answers every question it loaded, so the quiz itself
        // must be different now.
        '22023' => const ValidationFailure(ValidationReason.quizChanged),
        '42501' => const ValidationFailure(ValidationReason.courseUnavailable),
        'CT002' => const ValidationFailure(ValidationReason.tooManyAttempts),
        _ => error,
      };
    }
    return QuizResult(
      scorePercent: row['score_percent'] as int,
      isPassed: row['passed'] as bool,
      isLessonCompleted: row['completed'] as bool,
      isRight: (row['results'] as Map<String, dynamic>).cast<String, bool>(),
    );
  });
}

@visibleForTesting
Quiz? quizFromRow(Map<String, dynamic> row) {
  final questions = _ordered(row['questions']);
  if (questions.isEmpty) return null;
  return Quiz(
    passPercent: row['pass_percent'] as int,
    isPassed: (row['quiz_attempts'] as List<dynamic>).isNotEmpty,
    questions: [
      for (final question in questions)
        Question(
          id: question['id'] as String,
          prompt: question['prompt'] as String,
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

List<Map<String, dynamic>> _ordered(Object? rows) =>
    (rows! as List<dynamic>).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
