/// The quiz key of a course's entrance exam. Quizzes are found by key: a
/// lesson ID, or this.
String entranceExamKey(String courseId) => '$_entrance$courseId';

/// The course ID when [key] is an entrance exam, else null.
String? entranceCourseId(String key) =>
    key.startsWith(_entrance) ? key.substring(_entrance.length) : null;

const _entrance = 'entrance:';

/// The questions below a video or of a separate quiz. It never contains correct answers.
class Quiz {
  const Quiz({
    required this.passPercent,
    required this.isPassed,
    required this.questions,
    this.attempt,
    this.isSingleAttempt = false,
  });

  final int passPercent;

  /// The creator allows one attempt only.
  final bool isSingleAttempt;

  /// Whether any attempt passed, now or earlier.
  final bool isPassed;
  final List<Question> questions;

  /// The latest attempt, if it has typed answers or was the only one allowed.
  final TypedAttempt? attempt;

  Quiz withAttempt(TypedAttempt? attempt) => Quiz(
    passPercent: passPercent,
    isPassed: isPassed,
    questions: questions,
    attempt: attempt,
    isSingleAttempt: isSingleAttempt,
  );

  Quiz passed() => Quiz(
    passPercent: passPercent,
    isPassed: true,
    questions: questions,
    isSingleAttempt: isSingleAttempt,
  );
}

/// Multiple choice, true/false, or a typed answer.
class Question {
  const Question({
    required this.id,
    required this.prompt,
    required this.choices,
    this.isTyped = false,
  });

  static const maxTypedAnswer = 1000;

  final String id;
  final String prompt;

  /// Exactly one is correct. Empty for a typed answer.
  final List<AnswerChoice> choices;

  /// The learner types the answer, and the creator of the course marks it.
  final bool isTyped;

  /// The text of an answer: the chosen label, or what was typed.
  String? textOf(String? answer) => isTyped
      ? answer?.trim()
      : choices.where((choice) => choice.id == answer).firstOrNull?.label;
}

/// An earlier attempt. With typed answers it waits until the creator has marked
/// them.
class TypedAttempt {
  const TypedAttempt({
    required this.scorePercent,
    required this.isPassed,
    required this.answers,
  });

  /// Null while it waits.
  final int? scorePercent;
  final bool isPassed;

  /// Empty when the attempt had no typed answer.
  final List<GivenAnswer> answers;

  bool get isWaiting => scorePercent == null;
}

/// One question with the answer the learner gave.
class GivenAnswer {
  const GivenAnswer({
    required this.prompt,
    required this.text,
    required this.isRight,
  });

  final String prompt;
  final String text;

  /// Null while the answer is not marked.
  final bool? isRight;
}

class AnswerChoice {
  const AnswerChoice({required this.id, required this.label});

  final String id;
  final String label;
}

/// How the server graded one attempt.
class QuizResult {
  const QuizResult({
    required this.scorePercent,
    required this.isPassed,
    required this.isLessonCompleted,
    required this.isRight,
    this.isWaiting = false,
  });

  /// Typed answers must be marked first. There is no score yet.
  final bool isWaiting;
  final int scorePercent;
  final bool isPassed;

  /// The lesson is complete when it is also watched.
  final bool isLessonCompleted;

  /// Right or wrong, by question ID. Typed answers are missing.
  final Map<String, bool> isRight;
}
