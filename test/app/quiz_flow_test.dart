import 'dart:async';

import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  /// Opens the first lesson of the Arabic course, which has a quiz.
  Future<TestApp> open(
    WidgetTester tester,
    AppLanguage language, {
    AppFailure? quizFailure,
  }) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    app.quizzes
      ..add('a1', sampleQuiz(isArabic: true), sampleQuizKey)
      ..nextFailure = quizFailure;
    await app.start();
    await app.tap('أساسيات البرمجة');
    await app.tap(app.l10n.courseStart);
    return app;
  }

  bool canSubmit(WidgetTester tester, TestApp app) => tester
      .widget<FilledButton>(
        find.widgetWithText(FilledButton, app.l10n.quizSubmit),
      )
      .enabled;

  Future<void> scrollUp(WidgetTester tester) async {
    await tester.drag(find.byType(ListView).last, const Offset(0, 3000));
    await tester.pumpAndSettle();
  }

  /// Answers both questions, from the first one, and submits.
  Future<void> answer(TestApp app, String first, String second) async {
    await app.tap(first);
    await app.tap(app.l10n.commonNext);
    await app.tap(second);
    await app.tap(app.l10n.quizSubmit);
  }

  testInBothLanguages('failing shows what was wrong, and a retry can pass', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    expect(find.text(app.l10n.quizPassMark(70)), findsOneWidget);
    expect(find.text(app.l10n.lessonRuleQuiz), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('ما المتغير؟')).textDirection,
      TextDirection.rtl,
    );
    expect(find.text(app.l10n.quizQuestionNumber(1, 2)), findsOneWidget);
    expect(find.text('يمكن تغيير قيمته.'), findsNothing);
    await app.tap(app.l10n.commonNext);
    expect(
      find.text(app.l10n.quizQuestionNumber(1, 2)),
      findsOneWidget,
      reason: 'the answer is missing',
    );
    await app.tap('لون');
    await app.tap(app.l10n.commonNext);
    expect(find.text(app.l10n.quizQuestionNumber(2, 2)), findsOneWidget);
    expect(canSubmit(tester, app), isFalse, reason: 'one answer is missing');
    await app.tap(app.l10n.commonPrevious);

    await answer(app, 'لون', 'صحيح');
    expect(find.text(app.l10n.quizNotPassed), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text(app.l10n.quizRetry)).dy,
      lessThanOrEqualTo(tester.view.physicalSize.height),
      reason: 'the result scrolls into view',
    );
    expect(find.text(app.l10n.quizScore(50)), findsOneWidget);
    expect(find.text(app.l10n.quizRight), findsOneWidget);
    expect(find.text(app.l10n.quizWrong), findsOneWidget);

    // The result repeats the given answers. They cannot be changed.
    expect(find.text('لون'), findsOneWidget);
    expect(find.text('اسم لقيمة'), findsNothing);
    expect(find.byType(RadioGroup<String>), findsNothing);

    await app.tap(app.l10n.quizRetry);
    expect(find.text(app.l10n.quizWrong), findsNothing);
    expect(find.text(app.l10n.quizChoose), findsOneWidget);
    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(app.l10n.quizPassed), findsOneWidget);
    expect(find.text(app.l10n.quizScore(100)), findsOneWidget);
    expect(find.text(app.l10n.quizNowWatch), findsOneWidget);
    await scrollUp(tester);
    expect(find.text(app.l10n.lessonRuleQuiz), findsOneWidget);
    expect(find.text(app.l10n.lessonCompleted), findsNothing);

    // Watching completes it, because the quiz is passed.
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonCompleted), findsOneWidget);
  });

  testInBothLanguages('a watched lesson completes when the quiz is passed', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonCompleted), findsNothing);
    expect(find.text(app.l10n.lessonVideoWatched), findsOneWidget);
    expect(find.text(app.l10n.lessonPassQuiz), findsOneWidget);

    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(app.l10n.quizPassed), findsOneWidget);
    expect(find.text(app.l10n.quizLessonComplete), findsOneWidget);
    await scrollUp(tester);
    expect(find.text(app.l10n.lessonCompleted), findsOneWidget);

    // The course page and My Learning know it too.
    await app.back();
    expect(find.text(app.l10n.courseCompleted), findsOneWidget);
    await app.tap('المتغيرات');
    await tester.scrollUntilVisible(
      find.text(app.l10n.quizPassedBefore),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(app.l10n.quizPassedBefore), findsOneWidget);
    await app.back();
    await app.back();
    await app.tap(app.l10n.navLearning);
    expect(find.text(app.l10n.learningProgress(1, 1)), findsOneWidget);
  });

  testInBothLanguages('a failed submit keeps the answers', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.quizzes.nextFailure = const OfflineFailure();
    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    expect(app.quizzes.submitted, isEmpty);

    await app.tap(app.l10n.quizSubmit);
    expect(find.text(app.l10n.quizPassed), findsOneWidget);
  });

  testInBothLanguages('a quiz that did not load can be tried again', (
    tester,
    language,
  ) async {
    final app = await open(
      tester,
      language,
      quizFailure: const OfflineFailure(),
    );
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    await app.tap(app.l10n.commonRetry);
    expect(find.text('ما المتغير؟'), findsOneWidget);
  });

  testInBothLanguages('a lesson without a quiz shows no quiz', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.progress.openQuizzes.clear();
    await app.back();
    await app.back();
    await app.scrollTo('Flutter basics');
    await app.tap('Flutter basics');
    await tester.scrollUntilVisible(
      find.text('State'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await app.tap('State');
    expect(find.text(app.l10n.quizTitle), findsNothing);
    expect(find.text(app.l10n.lessonRule), findsOneWidget);
  });

  testInBothLanguages('leaving while the quiz is graded keeps the result', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    final gate = app.quizzes.gate = Completer<void>();
    await app.tap('اسم لقيمة');
    await app.tap(app.l10n.commonNext);
    await app.tap('صحيح');
    final submit = find.widgetWithText(FilledButton, app.l10n.quizSubmit);
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // The spinner never settles, so time is moved by hand.
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.courseCompleted), findsOneWidget);
  });

  testInBothLanguages('leaving a lesson keeps the answers', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await app.tap('اسم لقيمة');
    await app.back();
    await app.tap(app.l10n.courseStart);
    // It continues at the first question without an answer.
    await app.tap('صحيح');
    await app.tap(app.l10n.quizSubmit);
    expect(find.text(app.l10n.quizPassed), findsOneWidget);

    // A graded quiz starts empty.
    await app.back();
    await app.tap(app.l10n.commonContinue);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.quizQuestionNumber(1, 2)), findsOneWidget);
    expect(find.text(app.l10n.quizChoose), findsOneWidget);
  });

  testInBothLanguages('a course that closed meanwhile is explained', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.quizzes.nextFailure = const ValidationFailure(
      ValidationReason.courseUnavailable,
    );
    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(app.l10n.courseUnavailable), findsOneWidget);
  });

  testInBothLanguages('too many attempts are explained', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.quizzes.nextFailure = const ValidationFailure(
      ValidationReason.tooManyAttempts,
    );
    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(app.l10n.quizTooMany), findsOneWidget);
    // The answers are still there.
    await app.tap(app.l10n.quizSubmit);
    expect(find.text(app.l10n.quizPassed), findsOneWidget);
  });

  testInBothLanguages('passing a quiz makes the rest of the course appear', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    app.courses.gates.add('e2');
    app.quizzes.add('e2', sampleQuiz(isArabic: true), sampleQuizKey);
    await app.start();
    final l10n = app.l10n;
    final locked = find.text(l10n.courseNextLocked(1, 'Layouts'));
    await app.tap('Flutter basics');
    await tester.scrollUntilVisible(
      locked,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Going further'), findsNothing);
    expect(find.text('State'), findsNothing);

    await app.tap('Layouts');
    await answer(app, 'لون', 'صحيح');
    expect(find.text(l10n.quizNotPassed), findsOneWidget);
    await tester.scrollUntilVisible(
      locked,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(l10n.lessonOpenNext), findsNothing);

    await app.tap(l10n.quizRetry);
    await answer(app, 'اسم لقيمة', 'صحيح');
    expect(find.text(l10n.quizPassed), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(l10n.lessonOpenNext),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(locked, findsNothing);
    await app.tap(l10n.lessonOpenNext);
    expect(find.text('State'), findsOneWidget);
    await app.back();
    await tester.scrollUntilVisible(
      find.text('Going further'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  });

  testInBothLanguages('a quiz with one attempt asks first and has no retry', (
    tester,
    language,
  ) async {
    Quiz once({TypedAttempt? attempt}) => Quiz(
      passPercent: 70,
      isPassed: false,
      isSingleAttempt: true,
      questions: sampleQuiz(isArabic: true).questions,
      attempt: attempt,
    );
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    app.quizzes.add('a1', once(), sampleQuizKey);
    await app.start();
    await app.tap('أساسيات البرمجة');
    await app.tap(app.l10n.courseStart);
    final l10n = app.l10n;
    expect(find.text(l10n.quizSingleAttempt), findsOneWidget);

    await answer(app, 'لون', 'صحيح');
    expect(find.text(l10n.quizSingleConfirmBody), findsOneWidget);
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(app.quizzes.submitted, isEmpty);

    await app.tap(l10n.quizSubmit);
    await tester.tap(find.widgetWithText(TextButton, l10n.quizSubmit));
    await tester.pumpAndSettle();
    expect(app.quizzes.submitted, hasLength(1));
    expect(find.text(l10n.quizNotPassed), findsOneWidget);
    expect(find.text(l10n.quizAttemptUsed), findsOneWidget);
    expect(find.text(l10n.quizRetry), findsNothing);

    // Opening the lesson again shows the score, not the questions.
    app.quizzes.replace(
      'a1',
      once(
        attempt: const TypedAttempt(
          scorePercent: 50,
          isPassed: false,
          answers: [],
        ),
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await app.tap(app.l10n.commonContinue);
    await tester.scrollUntilVisible(
      find.text(l10n.quizAttemptUsed),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(l10n.quizScore(50)), findsOneWidget);
    expect(find.text(l10n.quizSubmit), findsNothing);
    expect(find.text(l10n.quizRetry), findsNothing);
  });
}
