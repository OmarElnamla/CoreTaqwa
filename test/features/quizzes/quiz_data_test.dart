import 'package:coretaqwa/features/quizzes/data/quiz_repository.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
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
      'latest': <dynamic>[],
      'passed': [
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
        'latest': <dynamic>[],
        'passed': <dynamic>[],
      }),
      isNull,
    );
  });

  test('an attempt with typed answers waits and is then marked', () {
    Quiz read(int? score, {required bool? isRight}) => quizFromRow({
      'pass_percent': 70,
      'questions': [
        {
          'id': 'q',
          'type': 'typed',
          'prompt': 'Why?',
          'position': 0,
          'answer_choices': <dynamic>[],
        },
      ],
      'passed': <dynamic>[],
      'latest': [
        {
          'score_percent': score,
          'passed': score == null ? null : score >= 70,
          'attempt_answers': [
            {
              'position': 0,
              'prompt': 'Why?',
              'answer': 'Because',
              'is_right': isRight,
            },
          ],
        },
      ],
    })!;
    final waiting = read(null, isRight: null);
    expect(waiting.questions.single.isTyped, isTrue);
    expect(waiting.attempt!.isWaiting, isTrue);
    expect(waiting.attempt!.answers.single.isRight, isNull);
    final marked = read(100, isRight: true).attempt!;
    expect(marked.isWaiting, isFalse);
    expect(marked.isPassed, isTrue);
    expect(marked.answers.single.isRight, isTrue);
  });

  test('a finished attempt is kept only when it was the only one allowed', () {
    Quiz read({required bool isSingle}) => quizFromRow({
      'pass_percent': 70,
      'single_attempt': isSingle,
      'questions': [
        {
          'id': 'q',
          'prompt': 'First',
          'position': 0,
          'answer_choices': <dynamic>[],
        },
      ],
      'latest': [
        {'score_percent': 40, 'passed': false, 'attempt_answers': <dynamic>[]},
      ],
      'passed': <dynamic>[],
    })!;
    expect(read(isSingle: false).attempt, isNull);
    final quiz = read(isSingle: true);
    expect(quiz.isSingleAttempt, isTrue);
    expect(quiz.attempt!.scorePercent, 40);
    expect(quiz.attempt!.isWaiting, isFalse);
  });
}
