import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/features/creator/data/course_plan_repository.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('PlanLinks', () {
    test('finds playlists and videos among other words, once each', () {
      final links = PlanLinks.fromText('''
My series: https://youtube.com/playlist?list=PLMnrQYtC5_9M&si=ijf
1) https://youtu.be/jNQXAC9IVRw, youtube.com/shorts/7xRvkC3iO_c
https://www.youtube.com/watch?v=jNQXAC9IVRw''');
      expect(links.playlistIds, ['PLMnrQYtC5_9M']);
      expect(links.videoIds, ['jNQXAC9IVRw', '7xRvkC3iO_c']);
      expect(links.unreadable, 0);
      expect(links.isEmpty, isFalse);
    });

    test('a video in a public playlist means the playlist, a mix does not', () {
      expect(
        PlanLinks.fromText(
          'https://www.youtube.com/watch?v=jNQXAC9IVRw&list=PLabc&index=2',
        ).playlistIds,
        ['PLabc'],
      );
      final mix = PlanLinks.fromText(
        'https://www.youtube.com/watch?v=jNQXAC9IVRw&list=RDjNQXAC9IVRw',
      );
      expect(mix.playlistIds, isEmpty);
      expect(mix.videoIds, ['jNQXAC9IVRw']);
    });

    test('counts links that cannot be used', () {
      final links = PlanLinks.fromText(
        'https://example.com/a youtube.com/@channel words '
        'https://youtube.com/playlist?list=WL',
      );
      expect(links.unreadable, 3);
      expect(links.isEmpty, isTrue);
      expect(PlanLinks.fromText(' \n ').unreadable, 0);
    });

    test('knows the limits of the server', () {
      String videos(int count) =>
          [for (var i = 0; i < count; i++) 'youtu.be/${'$i'.padLeft(11, 'x')}']
              .join('\n');
      expect(PlanLinks.fromText(videos(50)).isTooMany, isFalse);
      expect(PlanLinks.fromText(videos(51)).isTooMany, isTrue);
    });
  });

  group('CoursePlan', () {
    PlanLesson lesson(String title) =>
        PlanLesson(title: title, videoId: title, youtubeTitle: title);
    final plan = CoursePlan(
      title: 'T',
      description: 'D',
      isArabic: false,
      sections: [
        PlanSection(title: 'A', lessons: [lesson('1'), lesson('2')]),
        PlanSection(title: 'B', lessons: [lesson('3')]),
      ],
    );

    test('moving the last lesson removes the empty section', () {
      final moved = plan.moved(from: 1, lesson: 0, to: 0);
      expect(moved.sections.single.lessons.map((l) => l.title), [
        '1',
        '2',
        '3',
      ]);
      // The original stays as it was.
      expect(plan.sections, hasLength(2));
      expect(plan.sections.first.lessons, hasLength(2));
    });

    test('as text', () {
      expect(plan.asText, 'T\nD\n# A\n- 1\n- 2\n# B\n- 3');
    });
  });

  test('reads the answer of the server', () {
    final answer = chatAnswerFromJson({
      'reply': 'Hello',
      'skipped': 2,
      'left_out_ids': ['x'],
      'new_ids': <dynamic>[],
      'rewrite_quiz_ids': ['v'],
      'course': {
        'title': 'T',
        'description': '',
        'language': 'ar',
        'quiz_questions': 2,
        'quiz_wishes': 'easy',
        'minutes': 45,
        'is_time_fixed': false,
        'sections': [
          {
            'title': 'A',
            'lessons': [
              {'title': 'L', 'video_id': 'v', 'youtube_title': 'Y'},
            ],
          },
        ],
      },
    });
    expect(answer.reply, 'Hello');
    expect(answer.leftOutIds, ['x']);
    expect(answer.rewriteQuizIds, ['v']);
    final plan = answer.plan!;
    expect(plan.quizQuestions, 2);
    expect(plan.quizWishes, 'easy');
    expect(plan.minutes, 45);
    expect(plan.isTimeFixed, isFalse);
    expect(plan.isArabic, isTrue);
    expect(plan.skipped, 2);
    expect(plan.sections.single.lessons.single.youtubeTitle, 'Y');
  });

  test('explains why there is no plan', () {
    AppFailure failure(int status, [Object? details]) =>
        planFailure(FunctionException(status: status, details: details));
    Matcher because(ValidationReason reason) =>
        isA<ValidationFailure>().having((f) => f.reason, 'reason', reason);
    expect(
      failure(422, {'problem': 'no_videos'}),
      because(ValidationReason.planNoVideos),
    );
    expect(
      failure(422, {'problem': 'too_many_videos'}),
      because(ValidationReason.planTooMany),
    );
    expect(
      failure(429, {'problem': 'limit_reached'}),
      because(ValidationReason.planLimit),
    );
    expect(failure(403, {'problem': 'not_allowed'}), isA<PermissionFailure>());
    expect(failure(401, 'Invalid JWT'), isA<SessionExpiredFailure>());
    for (final status in [404, 500, 503, 504]) {
      expect(failure(status), because(ValidationReason.planUnavailable));
    }
  });
}
