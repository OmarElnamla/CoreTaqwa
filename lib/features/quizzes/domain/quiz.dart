/// The questions below a video or of a separate quiz. It never contains correct answers.
class Quiz {
  const Quiz({
    required this.passPercent,
    required this.isPassed,
    required this.questions,
  });

  final int passPercent;

  /// Whether any attempt passed, now or earlier.
  final bool isPassed;
  final List<Question> questions;

  Quiz passed() =>
      Quiz(passPercent: passPercent, isPassed: true, questions: questions);
}

/// Multiple choice or true/false. Both are a list with one correct choice.
class Question {
  const Question({
    required this.id,
    required this.prompt,
    required this.choices,
  });

  final String id;
  final String prompt;
  final List<AnswerChoice> choices;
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
  });

  final int scorePercent;
  final bool isPassed;

  /// The lesson is complete when it is also watched.
  final bool isLessonCompleted;

  /// Right or wrong, by question ID.
  final Map<String, bool> isRight;
}
