import 'package:coretaqwa/features/creator/data/creator_repository.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/creator/domain/youtube_link.dart';
import 'package:coretaqwa/features/creator/presentation/course_time_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hours and minutes become one number', () {
    expect(courseMinutesFrom('', ''), isNull);
    expect(courseMinutesFrom('0', '0'), isNull);
    expect(courseMinutesFrom('1', '30'), 90);
    expect(courseMinutesFrom('٢', ''), 120);
  });

  group('videoIdFromLink', () {
    const id = 'jNQXAC9IVRw';
    for (final link in [
      'https://www.youtube.com/watch?v=$id',
      'https://www.youtube.com/watch?list=PL1&v=$id&t=10s',
      'https://youtu.be/$id?si=abc',
      'youtu.be/$id',
      ' http://m.youtube.com/watch?v=$id ',
      'https://youtube.com/shorts/$id',
      'https://www.youtube.com/live/$id?feature=share',
      'https://www.youtube.com/embed/$id',
    ]) {
      test('accepts $link', () => expect(videoIdFromLink(link), id));
    }
    for (final link in [
      '',
      id,
      'hello world',
      'https://vimeo.com/$id',
      'https://youtube.com.evil.example/watch?v=$id',
      'https://www.youtube.com/watch?v=short',
      'https://www.youtube.com/watch?v=%',
      'https://www.youtube.com/@channel',
      'https://www.youtube.com/playlist?list=PL1',
      'javascript://youtu.be/$id',
    ]) {
      test('refuses "$link"', () => expect(videoIdFromLink(link), isNull));
    }
  });

  test('a question names its first problem', () {
    QuestionProblem? problem(
      String prompt,
      List<String> choices,
      int? correct, {
      QuestionType type = QuestionType.multipleChoice,
    }) => QuestionDraft(
      type: type,
      prompt: prompt,
      choices: choices,
      correct: correct,
    ).problem;
    expect(problem(' ', ['a', 'b'], 0), QuestionProblem.noPrompt);
    expect(problem('Q', ['a', ' '], 0), QuestionProblem.emptyChoice);
    expect(problem('Q', ['a', 'b'], null), QuestionProblem.noCorrectAnswer);
    expect(problem('Q', ['a', 'b'], 1), isNull);
    expect(problem('Q', [], 1, type: QuestionType.trueFalse), isNull);
    expect(problem('Q', [], null, type: QuestionType.typed), isNull);
  });

  test('a database row becomes a course with its answers', () {
    final course = managedCourseFromRow({
      'id': 'c',
      'creator_id': 'u',
      'creator': {'nickname': 'badr'},
      'title': 'T',
      'description': 'D',
      'language': 'ar',
      'status': 'pending_review',
      'rejection_reason': null,
      'submitted_at': '2026-12-27T10:00:00.123456+00:00',
      'trailer_video_id': 'b_sQ9bMltGU',
      'opens_at': '2027-01-01T18:00:00+00:00',
      'open_days': null,
      'chosen_close_at': '2027-01-08T18:00:00+00:00',
      'estimated_minutes': 95,
      'closes_at': null,
      'sections': [
        {
          'id': 's',
          'title': 'S',
          'position': 0,
          'lessons': [
            {
              'id': 'l',
              'title': 'L',
              'youtube_video_id': 'jNQXAC9IVRw',
              'pass_percent': 60,
              'position': 0,
              'questions': [
                {
                  'type': 'multiple_choice',
                  'prompt': 'Q',
                  'position': 0,
                  'answer_choices': [
                    {'id': 'b', 'label': 'B', 'position': 1},
                    {'id': 'a', 'label': 'A', 'position': 0},
                  ],
                  'answer_keys': {'choice_id': 'b'},
                },
              ],
            },
            {
              'id': 'q',
              'title': 'Separate quiz',
              'youtube_video_id': null,
              'pass_percent': 70,
              'position': 1,
              'questions': <Map<String, Object?>>[],
            },
          ],
        },
      ],
    });
    expect(course.status, CourseStatus.pendingReview);
    expect(course.status.isEditable, isFalse);
    expect(course.submittedAt, '2026-12-27T10:00:00.123456+00:00');
    final lesson = course.lesson('l')!;
    expect(lesson.details.passPercent, 60);
    expect(lesson.quiz.single.choices, ['A', 'B']);
    expect(lesson.quiz.single.correct, 1);
    expect(lesson.isQuiz, isFalse);
    expect(course.lesson('q')!.isQuiz, isTrue);
    expect(course.details.trailerVideoId, 'b_sQ9bMltGU');
    expect(course.details.opensAt, DateTime.utc(2027, 1, 1, 18));
    expect(course.details.openDays, isNull);
    expect(course.details.closesAt, DateTime.utc(2027, 1, 8, 18));
    expect(course.isUpcoming, isFalse, reason: 'it is not published');
    expect(course.details.minutes, 95);
    expect(course.isClosed, isFalse);
  });
}
