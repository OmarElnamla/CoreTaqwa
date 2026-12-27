import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../courses/domain/course.dart';
import '../../lessons/presentation/progress_controller.dart';
import '../data/quiz_repository.dart';
import '../domain/quiz.dart';

/// The quiz of one lesson, by lesson ID. Null when the lesson has none.
final quizControllerProvider = AsyncNotifierProvider.autoDispose
    .family<QuizController, QuizState?, String>(QuizController.new);

/// Answers that were not submitted yet, by lesson ID, so that leaving a lesson
/// does not lose them. They are forgotten when the app closes.
final _draftsProvider = Provider<Map<String, Map<String, String>>>((ref) {
  // They belong to one user.
  ref.watch(currentUserIdProvider);
  return {};
});

class QuizState {
  const QuizState({
    required this.quiz,
    this.answers = const {},
    this.isSubmitting = false,
    this.failure,
    this.result,
  });

  final Quiz quiz;

  /// The chosen choice ID, by question ID.
  final Map<String, String> answers;
  final bool isSubmitting;

  /// Why the last submit failed. The answers are kept.
  final AppFailure? failure;

  /// Null until the answers are graded.
  final QuizResult? result;

  bool get canAnswer => !isSubmitting && result == null;
  bool get hasAllAnswers => answers.length == quiz.questions.length;
}

class QuizController extends AsyncNotifier<QuizState?> {
  QuizController(this.lessonId);

  final String lessonId;

  String? get _userId => ref.read(authControllerProvider).userId;

  @override
  Future<QuizState?> build() async {
    // Attempts belong to one user: start again when the user changes.
    ref.watch(authControllerProvider.select((status) => status.userId));
    final quiz = await ref.watch(quizRepositoryProvider).fetchQuiz(lessonId);
    if (quiz == null) return null;
    final draft = ref.watch(_draftsProvider)[lessonId] ?? const {};
    return QuizState(
      quiz: quiz,
      answers: {
        // The creator may have changed the quiz in the meantime.
        for (final question in quiz.questions)
          if (question.choices.any((c) => c.id == draft[question.id]))
            question.id: draft[question.id]!,
      },
    );
  }

  void choose(String questionId, String choiceId) {
    final current = state.value;
    if (current == null || !current.canAnswer) return;
    final answers = {...current.answers, questionId: choiceId};
    ref.read(_draftsProvider)[lessonId] = answers;
    state = AsyncData(QuizState(quiz: current.quiz, answers: answers));
  }

  /// Sends the answers to be graded. [progress] is what the lesson shows now.
  Future<void> submit(LessonProgress progress) async {
    final current = state.value;
    if (current == null || !current.canAnswer || !current.hasAllAnswers) return;
    state = AsyncData(
      QuizState(
        quiz: current.quiz,
        answers: current.answers,
        isSubmitting: true,
      ),
    );
    // Leaving the lesson now must not lose the result.
    final link = ref.keepAlive();
    final userId = _userId;
    try {
      final result = await ref
          .read(quizRepositoryProvider)
          .submit(lessonId: lessonId, answers: current.answers);
      if (!ref.mounted || _userId != userId) return;
      ref.read(_draftsProvider).remove(lessonId);
      ref
          .read(progressControllerProvider.notifier)
          .recordQuiz(
            lessonId,
            shown: progress,
            isCompleted: result.isLessonCompleted,
          );
      state = AsyncData(
        QuizState(
          quiz: result.isPassed ? current.quiz.passed() : current.quiz,
          answers: current.answers,
          result: result,
        ),
      );
    } on AppFailure catch (failure) {
      if (!ref.mounted || _userId != userId) return;
      state = AsyncData(
        QuizState(
          quiz: current.quiz,
          answers: current.answers,
          failure: failure,
        ),
      );
      if (failure case ValidationFailure(
        reason: ValidationReason.quizChanged,
      )) {
        await _loadChangedQuiz(failure);
      }
    } finally {
      link.close();
    }
  }

  /// Shows the new questions, and why the answers are gone.
  Future<void> _loadChangedQuiz(AppFailure reason) async {
    try {
      final quiz = await ref.read(quizRepositoryProvider).fetchQuiz(lessonId);
      if (!ref.mounted) return;
      state = AsyncData(
        quiz == null ? null : QuizState(quiz: quiz, failure: reason),
      );
    } on AppFailure {
      // The old questions stay. Submitting again tries again.
    }
  }

  /// Clears the answers for a new attempt.
  void restart() {
    final current = state.value;
    if (current?.result == null) return;
    state = AsyncData(QuizState(quiz: current!.quiz));
  }
}
