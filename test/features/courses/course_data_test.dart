import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/widgets/paged_list.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/auth/presentation/auth_controller.dart';
import 'package:coretaqwa/features/courses/data/course_repository.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/courses/presentation/course_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

void main() {
  test('a database row becomes a course in the right order', () {
    final course = courseFromRow({
      'id': 'c',
      'title': 'T',
      'description': '',
      'language': 'ar',
      'creator_id': 'badr-id',
      'creator': {'nickname': 'badr'},
      'trailer_video_id': 'trailer',
      'closes_at': '2026-12-30T00:00:00Z',
      'sections': [
        {'title': 'Second', 'position': 1, 'lessons': <dynamic>[]},
        {
          'title': 'First',
          'position': 0,
          'lessons': [
            {
              'id': 'l2',
              'title': 'B',
              // A separate quiz.
              'youtube_video_id': null,
              'position': 1,
              'lesson_progress': <dynamic>[],
            },
            {
              'id': 'l1',
              'title': 'A',
              'youtube_video_id': 'v1',
              'position': 0,
              'lesson_progress': [
                {
                  'watched_seconds': 90,
                  'watched_at': '2026-12-26T00:00:00Z',
                  'completed_at': '2026-12-26T00:00:00Z',
                },
              ],
            },
          ],
        },
      ],
    });
    expect(course.isArabic, isTrue);
    expect(course.creatorNickname, 'badr');
    expect(course.sections.map((s) => s.title), ['First', 'Second']);
    expect(course.lessons.map((l) => l.id), ['l1', 'l2']);
    expect(course.lesson('l1')!.progress.isWatched, isTrue);
    expect(course.lesson('l1')!.progress.isCompleted, isTrue);
    expect(course.nextLesson!.id, 'l2');
    expect(course.lesson('l2')!.isQuiz, isTrue);
    expect(course.trailerVideoId, 'trailer');
    expect(course.closesAt, DateTime.utc(2026, 12, 30));
  });

  test('a course that is not open yet shows no lessons', () {
    final course = courseFromRow({
      'id': 'c',
      'title': 'T',
      'description': '',
      'language': 'ar',
      'creator_id': 'badr-id',
      'creator': {'nickname': 'badr'},
      'trailer_video_id': null,
      'opens_at': '2027-01-01T18:00:00+00:00',
      'closes_at': null,
      'sections': [
        {
          'title': 'First',
          'position': 0,
          // Only its creator and admins get these from the server.
          'lessons': [
            {
              'id': 'l1',
              'title': 'A',
              'youtube_video_id': 'v1',
              'position': 0,
              'lesson_progress': <dynamic>[],
            },
          ],
        },
      ],
    });
    expect(course.opensAt, DateTime.utc(2027, 1, 1, 18));
    expect(course.sections.single.title, 'First');
    expect(course.lessons, isEmpty);
    expect(course.nextLesson, isNull);
  });

  test('the next lesson continues into the next section', () {
    final course = sampleCourses().last;
    expect(course.lessonAfter('e2')!.id, 'e3');
    expect(course.lessonAfter('e3'), isNull);
    expect(course.isStarted, isFalse);

    const done = LessonProgress(isStarted: true, isCompleted: true);
    expect(course.withProgress({'e1': done}).nextLesson!.id, 'e2');
    final finished = course.withProgress({'e1': done, 'e2': done, 'e3': done});
    expect(finished.nextLesson, isNull);
  });

  group('Home pages', () {
    late FakeCourseRepository courses;
    late ProviderContainer container;

    Course numbered(int n) => Course(
      id: '$n',
      title: 'Course $n',
      description: '',
      isArabic: false,
      creatorId: 'amal-id',
      creatorNickname: 'amal',
      sections: const [],
    );

    Future<PagedList<CourseSummary>> load() =>
        container.read(publishedCoursesProvider.future);
    PagedList<CourseSummary> list() =>
        container.read(publishedCoursesProvider).requireValue;

    setUp(() async {
      courses = FakeCourseRepository(FakeProgressRepository())
        ..courses.addAll([for (var n = 0; n < 45; n++) numbered(n)]);
      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(const Guest('guest-id')),
          ),
          courseRepositoryProvider.overrideWithValue(courses),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider.notifier).restore();
      container.listen(publishedCoursesProvider, (_, _) {});
    });

    test('loads page by page until the end', () async {
      expect((await load()).items, hasLength(20));
      final more = container.read(publishedCoursesProvider.notifier);
      // A second call while one is running must not load a page twice.
      await Future.wait([more.loadMore(), more.loadMore()]);
      expect(list().items, hasLength(40));
      expect(list().hasMore, isTrue);
      await more.loadMore();
      expect(list().items, hasLength(45));
      expect(list().hasMore, isFalse);
    });

    test('a course published in between does not appear twice', () async {
      await load();
      courses.courses.insert(0, numbered(99));
      await container.read(publishedCoursesProvider.notifier).loadMore();
      final ids = list().items.map((course) => course.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, hasLength(39));
    });

    test('a failed page keeps the list and can be tried again', () async {
      await load();
      final more = container.read(publishedCoursesProvider.notifier);
      courses.nextFailure = const OfflineFailure();
      await more.loadMore();
      expect(list().items, hasLength(20));
      expect(list().moreFailure, isA<OfflineFailure>());
      await more.loadMore();
      expect(list().items, hasLength(40));
      expect(list().moreFailure, isNull);
    });
  });
}
