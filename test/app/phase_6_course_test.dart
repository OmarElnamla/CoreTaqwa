import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/widgets/closing_tag.dart';
import 'package:coretaqwa/core/widgets/youtube_logo.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Trailers, limited courses and separate quizzes, for learners and creators.
void main() {
  Course course({String? trailer, DateTime? closesAt}) => Course(
    id: 'c',
    title: 'Seven days',
    description: '',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    trailerVideoId: trailer,
    closesAt: closesAt,
    sections: const [
      Section(
        title: 'Section',
        lessons: [
          Lesson(id: 'l1', title: 'A video', videoId: 'video-1'),
          Lesson(id: 'q1', title: 'Final test', videoId: null),
          Lesson(id: 'l2', title: 'Last video', videoId: 'video-2'),
        ],
      ),
    ],
  );

  Future<TestApp> learner(
    WidgetTester tester,
    AppLanguage language,
    Course course,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course);
    app.quizzes
      ..add('q1', sampleQuiz(isArabic: false), sampleQuizKey)
      ..separate.add('q1');
    await app.start();
    return app;
  }

  Future<TestApp> creator(
    WidgetTester tester,
    AppLanguage language, {
    bool withLesson = true,
  }) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', isArabic: false),
    );
    await app.creator.addSection(id, 'Section');
    if (withLesson) {
      await app.creator.addLesson(
        app.creator.courses[id]!.sections.single.id,
        const LessonDetails(title: 'Lesson one', videoId: 'jNQXAC9IVRw'),
      );
    }
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    return app;
  }

  ManagedCourse only(TestApp app) => app.creator.courses.values.single;

  test('the closing time is rounded in a way that is never too long', () {
    final l10n = TestApp.englishTexts;
    String text(Duration left) => closingText(left, l10n);
    expect(text(const Duration(days: 7)), 'Closes in 7 days');
    expect(text(const Duration(days: 6, hours: 23)), 'Closes in 7 days');
    expect(text(const Duration(days: 1, hours: 2)), 'Closes in 1 day');
    expect(text(const Duration(hours: 5)), 'Closes in 5 hours');
    expect(text(const Duration(minutes: 10)), 'Closes in 1 hour');
    expect(text(Duration.zero), 'Closed');
    expect(text(const Duration(days: -1)), 'Closed');
  });

  testInBothLanguages('a trailer plays on the course page without progress', (
    tester,
    language,
  ) async {
    final app = await learner(tester, language, course(trailer: 'trailer-id'));
    await app.tap('Seven days');
    expect(find.text(app.l10n.courseTrailer), findsOneWidget);
    expect(app.player.videoId, 'trailer-id');
    expect(find.byType(YouTubeLogo), findsOneWidget);
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    expect(app.progress.calls, isEmpty);
    await app.tap(app.l10n.courseStart);
    expect(app.player.videoId, 'video-1');
  });

  testInBothLanguages('a separate quiz has no player and counts when passed', (
    tester,
    language,
  ) async {
    final app = await learner(tester, language, course());
    expect(find.text(app.l10n.courseLessons(2)), findsOneWidget);
    expect(find.text(app.l10n.courseQuizzes(1)), findsOneWidget);
    await app.tap('Seven days');
    await app.tap('A video');
    await app.tap(app.l10n.quizOpenNext);
    expect(find.text('Final test'), findsOneWidget);
    expect(find.text(app.l10n.quizItemRule), findsOneWidget);
    expect(find.byType(YouTubeLogo), findsNothing);

    await app.tap('A part of the screen');
    await app.tap(app.l10n.commonNext);
    await app.tap('True');
    await app.tap(app.l10n.quizSubmit);
    expect(find.text(app.l10n.quizPassed), findsOneWidget);
    expect(find.text(app.l10n.quizNowWatch), findsNothing);
    await app.tap(app.l10n.lessonOpenNext);
    expect(app.player.videoId, 'video-2');
    await app.back();
    expect(find.text(app.l10n.learningProgress(1, 3)), findsOneWidget);
  });

  testInBothLanguages('a limited course says when it closes, then closes', (
    tester,
    language,
  ) async {
    final app = await learner(
      tester,
      language,
      course(closesAt: DateTime.now().add(const Duration(days: 3))),
    );
    expect(find.text(app.l10n.courseClosesDays(3)), findsOneWidget);
    await app.tap('Seven days');
    expect(find.byType(ClosingTimeTag), findsOneWidget);
    await app.tap('A video');
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    await app.back();
    await app.back();

    app.courses.closed.add('c');
    await app.refresh();
    expect(find.text('Seven days'), findsNothing);
    await app.tap(app.l10n.navLearning);
    expect(find.text('Seven days'), findsOneWidget);
    expect(find.text(app.l10n.learningClosed), findsOneWidget);
    expect(find.text(app.l10n.learningProgress(1, 3)), findsOneWidget);
    await app.tap('Seven days');
    expect(find.text(app.l10n.learningClosed), findsOneWidget);
  });

  testInBothLanguages('a creator adds a trailer and a time limit', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.creatorEditDetails);
    await app.type(l10n.creatorTrailer, 'not a link');
    await app.tap(l10n.creatorLimited);
    expect(find.widgetWithText(TextFormField, '7'), findsOneWidget);
    await app.type(l10n.creatorDays, '400');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorLinkInvalid), findsOneWidget);
    expect(find.text(l10n.creatorDaysInvalid), findsOneWidget);

    await app.type(l10n.creatorTrailer, 'https://youtu.be/jNQXAC9IVRw');
    await app.type(l10n.creatorDays, '٧');
    await tester.pumpAndSettle();
    expect(app.player.videoId, 'jNQXAC9IVRw');
    await app.tap(l10n.commonSave);
    expect(only(app).details.trailerVideoId, 'jNQXAC9IVRw');
    expect(only(app).details.openDays, 7);
    expect(find.text(l10n.courseTrailer), findsOneWidget);
    expect(find.text(l10n.creatorOpenDays(7)), findsOneWidget);

    // Both can be removed again.
    await app.tap(l10n.creatorEditDetails);
    await app.type(l10n.creatorTrailer, '');
    await app.tap(l10n.creatorLimited);
    await app.tap(l10n.commonSave);
    expect(only(app).details.trailerVideoId, isNull);
    expect(only(app).details.openDays, isNull);
  });

  testInBothLanguages('a creator adds a separate quiz', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language, withLesson: false);
    final l10n = app.l10n;
    await app.tap(l10n.creatorAddQuiz);
    expect(find.text(l10n.creatorSeparateQuizIntro), findsOneWidget);
    expect(find.text(l10n.creatorLink), findsNothing);
    await app.type(l10n.creatorTitle, 'Final test');
    await app.tap(l10n.commonSave);

    // The questions come next. Without any, the course is not ready.
    expect(find.text(l10n.creatorSeparateQuizEmpty), findsOneWidget);
    await app.back();
    await app.back();
    expect(find.text(l10n.creatorSeparateQuizCount(0)), findsOneWidget);
    await app.tap(l10n.creatorSubmit);
    expect(find.text(l10n.creatorEmptyQuiz), findsOneWidget);

    await app.tap('Final test');
    await app.tap(l10n.creatorEditQuiz);
    await app.tap(l10n.creatorAddTrueFalse);
    await tester.enterText(
      find.widgetWithText(TextField, l10n.creatorQuestion),
      'Is it?',
    );
    await app.tap('True');
    await app.tap(l10n.commonSave);
    await app.back();
    expect(find.text(l10n.creatorSeparateQuizCount(1)), findsOneWidget);
    await app.tap(l10n.creatorSubmit);
    expect(only(app).status, CourseStatus.pendingReview);
    expect(only(app).sections.single.lessons.single.isQuiz, isTrue);
  });

  testInBothLanguages('a closed course is opened again', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.back();
    void close() => app.creator.replace(
      only(app).id,
      status: CourseStatus.published,
      closesAt: DateTime.now().subtract(const Duration(days: 1)),
    );
    close();
    await app.refresh();
    expect(find.text(l10n.courseClosed), findsOneWidget);
    await app.tap('My course');
    expect(find.text(l10n.creatorClosedBody), findsOneWidget);
    await app.tap(l10n.creatorOpenAgain);
    await app.tap(l10n.commonCancel);
    expect(only(app).isClosed, isTrue);

    await app.tap(l10n.creatorOpenAgain);
    await app.type(l10n.creatorDays, '3');
    await app.tap(l10n.creatorOpenAgain);
    expect(only(app).isClosed, isFalse);
    expect(
      only(app).closesAt!.difference(DateTime.now()).inHours,
      inInclusiveRange(71, 72),
    );
    expect(find.byType(ClosingTimeTag), findsOneWidget);

    close();
    await app.back();
    await app.tap('My course');
    await app.tap(l10n.creatorOpenAgain);
    await app.tap(l10n.creatorLimited);
    await app.tap(l10n.creatorOpenAgain);
    expect(only(app).closesAt, isNull);
    expect(find.text(l10n.creatorPublishedBody), findsOneWidget);
  });
}
