import 'package:coretaqwa/features/quizzes/data/quiz_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a database row becomes a quiz in the right order', () {
    final quiz = quizFromRow({
      'pass_percent': 60,
      'questions': [
        {
          'id': 'q2',
          'prompt': 'Second',
          'position': 1,
          'answer_choices': <dynamic>[],
        },
        {
          'id': 'q1',
          'prompt': 'First',
          'position': 0,
          'answer_choices': [
            {'id': 'b', 'label': 'B', 'position': 1},
            {'id': 'a', 'label': 'A', 'position': 0},
          ],
        },
      ],
      'quiz_attempts': [
        {'id': 'x'},
      ],
    })!;
    expect(quiz.passPercent, 60);
    expect(quiz.isPassed, isTrue);
    expect(quiz.questions.map((q) => q.id), ['q1', 'q2']);
    expect(quiz.questions.first.choices.map((c) => c.id), ['a', 'b']);
  });

  test('a lesson without questions has no quiz', () {
    expect(
      quizFromRow({
        'pass_percent': 70,
        'questions': <dynamic>[],
        'quiz_attempts': <dynamic>[],
      }),
      isNull,
    );
  });
}
