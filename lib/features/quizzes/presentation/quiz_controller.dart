import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../certificates/presentation/certificate_providers.dart';
import '../../courses/domain/course.dart';
import '../../courses/presentation/course_providers.dart';
import '../../lessons/presentation/progress_controller.dart';
import '../../study/presentation/study_providers.dart';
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
    this.index = 0,
    this.isSubmitting = false,
    this.failure,
    this.result,
    this.attempt,
  });

  final Quiz quiz;

  /// The chosen choice ID or the typed text, by question ID.
  final Map<String, String> answers;

  /// The question on screen. Kept here, so that scrolling does not lose it.
  final int index;
  final bool isSubmitting;

  /// Why the last submit failed. The answers are kept.
  final AppFailure? failure;

  /// Null until the answers are graded.
  final QuizResult? result;

  /// An earlier attempt, shown until the learner starts again.
  final TypedAttempt? attempt;

  Question get question => quiz.questions[index];
  bool get isLastQuestion => index == quiz.questions.length - 1;
  bool get canAnswer => !isSubmitting && result == null && attempt == null;
  bool get canRetry => !quiz.isSingleAttempt;

  /// The only attempt is over and did not pass.
  bool get isLost =>
      quiz.isSingleAttempt &&
      !quiz.isPassed &&
      (result != null || attempt?.isWaiting == false);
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
    final answers = {
      // The creator may have changed the quiz in the meantime.
      for (final question in quiz.questions)
        if (question.textOf(draft[question.id]) != null)
          question.id: draft[question.id]!,
    };
    final open = quiz.questions.indexWhere((q) => !answers.containsKey(q.id));
    final attempt = quiz.attempt;
    if (attempt != null &&
        (attempt.isWaiting || quiz.isSingleAttempt || answers.isEmpty)) {
      return QuizState(quiz: quiz, attempt: attempt);
    }
    return QuizState(
      quiz: quiz,
      answers: answers,
      index: open < 0 ? quiz.questions.length - 1 : open,
    );
  }

  /// Shows another question. The answers stay.
  void goTo(int index) {
    final current = state.value;
    if (current == null || !current.canAnswer) return;
    state = AsyncData(
      QuizState(quiz: current.quiz, answers: current.answers, index: index),
    );
  }

  /// [answer] is a choice ID or typed text. Blank text is no answer.
  void answer(String questionId, String answer) {
    final current = state.value;
    if (current == null || !current.canAnswer) return;
    final answers = {...current.answers, questionId: answer};
    if (answer.trim().isEmpty) answers.remove(questionId);
    ref.read(_draftsProvider)[lessonId] = answers;
    state = AsyncData(
      QuizState(quiz: current.quiz, answers: answers, index: current.index),
    );
  }

  /// Sends the answers to be graded. [progress] is what the lesson shows now.
  Future<void> submit(LessonProgress progress) async {
    final current = state.value;
    if (current == null || !current.canAnswer || !current.hasAllAnswers) return;
    state = AsyncData(
      QuizState(
        quiz: current.quiz,
        answers: current.answers,
        index: current.index,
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
      if (entranceCourseId(lessonId) case final courseId?) {
        // The lessons open now.
        if (result.isPassed) ref.invalidate(courseProvider(courseId));
      } else {
        if (result.isPassed) ref.invalidate(certificateProgressProvider);
        ref
          ..invalidate(streakProvider)
          ..invalidate(mistakesProvider);
        ref
            .read(progressControllerProvider.notifier)
            .recordQuiz(
              lessonId,
              shown: progress,
              isCompleted: result.isLessonCompleted,
            );
      }
      if (result.isWaiting) {
        state = AsyncData(
          QuizState(quiz: current.quiz, attempt: _waiting(current, result)),
        );
        return;
      }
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
          index: current.index,
          failure: failure,
        ),
      );
      if (failure case ValidationFailure(
        reason: ValidationReason.quizChanged ||
            ValidationReason.attemptWaiting ||
            ValidationReason.attemptUsed,
      )) {
        await _loadChangedQuiz(failure);
      }
    } finally {
      link.close();
    }
  }

  /// What the server will answer when the quiz is opened again.
  static TypedAttempt _waiting(QuizState state, QuizResult result) =>
      TypedAttempt(
        scorePercent: null,
        isPassed: false,
        answers: [
          for (final question in state.quiz.questions)
            GivenAnswer(
              prompt: question.prompt,
              text: question.textOf(state.answers[question.id]) ?? '',
              isRight: result.isRight[question.id],
            ),
        ],
      );

  /// Shows the new questions, and why the answers are gone.
  Future<void> _loadChangedQuiz(AppFailure reason) async {
    try {
      final quiz = await ref.read(quizRepositoryProvider).fetchQuiz(lessonId);
      if (!ref.mounted) return;
      state = AsyncData(
        quiz == null
            ? null
            : QuizState(quiz: quiz, failure: reason, attempt: quiz.attempt),
      );
    } on AppFailure {
      // The old questions stay. Submitting again tries again.
    }
  }

  /// Clears the answers for a new attempt.
  void restart() {
    final current = state.value;
    if (current == null || !current.canRetry) return;
    final isMarked = !(current.attempt?.isWaiting ?? true);
    if (current.result == null && !isMarked) return;
    state = AsyncData(QuizState(quiz: current.quiz));
  }
}
