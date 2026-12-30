import 'package:coretaqwa/features/study/data/study_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a mistake keeps the order of its choices', () {
    final mistake = mistakeFromRow({
      'questions': {
        'id': 'q',
        'prompt': 'P',
        'answer_choices': [
          {'id': 'b', 'label': 'B', 'position': 1},
          {'id': 'a', 'label': 'A', 'position': 0},
        ],
        'lessons': {
          'title': 'L',
          'sections': {
            'courses': {'title': 'C', 'language': 'ar'},
          },
        },
      },
    });
    expect(mistake.question.choices.map((choice) => choice.id), ['a', 'b']);
    expect(mistake.isArabic, isTrue);
  });

  test('a note survives when its lesson is not available', () {
    final note = noteFromRow({'lesson_id': 'l', 'body': 'B', 'lessons': null});
    expect(note.courseId, isNull);
    expect(note.body, 'B');
  });
}
