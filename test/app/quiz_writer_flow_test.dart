import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const _question = QuestionDraft(
  type: QuestionType.multipleChoice,
  prompt: 'Which color?',
  choices: ['Red', 'Blue'],
  correct: 1,
);
const _trueFalse = QuestionDraft(
  type: QuestionType.trueFalse,
  prompt: 'Is it so?',
  choices: [],
  correct: 0,
);

void main() {
  // Five videos, so that the quizzes come in two groups.
  Future<TestApp> openPlan(
    WidgetTester tester,
    AppLanguage language, {
    bool withQuizzes = true,
    AppFailure? quizFailure,
  }) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    app.plans
      ..answer = CoursePlan(
        title: 'Stories',
        description: '',
        isArabic: false,
        quizQuestions: withQuizzes ? 4 : 0,
        quizWishes: 'My wishes',
        sections: [
          PlanSection(
            title: 'First',
            lessons: [
              for (var i = 1; i <= 5; i++)
                PlanLesson(
                  title: 'Lesson $i',
                  videoId: 'video$i',
                  youtubeTitle: 'Video $i',
                ),
            ],
          ),
        ],
      )
      ..quizzes = {
        'video1': [_question, _trueFalse],
      }
      ..nextQuizFailure = quizFailure;
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap(app.l10n.creatorNewCourse);
    await app.tap(app.l10n.planEntry);
    await app.say('https://youtu.be/jNQXAC9IVRw');
    expect(app.plans.quizGroups, isEmpty);
    await app.tap(app.l10n.chatReview);
    return app;
  }

  testInBothLanguages('every video is asked for, and drafts are marked', (
    tester,
    language,
  ) async {
    final app = await openPlan(tester, language);
    final l10n = app.l10n;
    expect(app.plans.quizGroups.map((group) => group.length), [4, 1]);
    expect(find.text(l10n.planQuizCheck(2)), findsOneWidget);
    expect(find.text(l10n.planQuizAdd), findsNWidgets(4));
    expect(app.plans.askedQuizzes, everyElement((4, 'My wishes')));
    expect(find.text(l10n.planQuizzesMissing(4)), findsOneWidget);

    await app.tap(l10n.planQuizCheck(2));
    expect(find.text(l10n.planQuizWeak), findsOneWidget);
    expect(find.text('Which color?'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
    await tester.tap(find.byTooltip(l10n.commonDelete).last);
    await tester.pumpAndSettle();
    await app.back();
    expect(find.text(l10n.planQuizCheck(1)), findsOneWidget);

    await app.tap(l10n.planSave);
    final lessons = app.plans.saved.single.sections.single.lessons;
    expect(lessons.first.quiz, [_question]);
    expect(lessons.last.quiz, isEmpty);
  });

  testInBothLanguages('the chat can have one quiz written again', (
    tester,
    language,
  ) async {
    final app = await openPlan(tester, language);
    final l10n = app.l10n;
    await app.back();
    // Opening the course again asks for nothing.
    await app.tap(l10n.chatReview);
    expect(app.plans.quizGroups, hasLength(2));
    await app.tap(l10n.chatBack);

    app.plans
      ..quizzes = {
        'video1': [_trueFalse],
      }
      ..answers.add(
        ChatAnswer(
          reply: 'Done',
          plan: app.plans.answer,
          rewriteQuizIds: const ['video1'],
        ),
      );
    await app.say('Make the first quiz easier');
    expect(app.plans.askedPlans.last!.lessons.first.quiz, hasLength(2));
    await app.tap(l10n.chatReview);
    expect(app.plans.quizGroups.last, ['video1']);
    expect(find.text(l10n.planQuizCheck(1)), findsOneWidget);
  });

  testInBothLanguages('a pasted text gives a quiz without the warning', (
    tester,
    language,
  ) async {
    final app = await openPlan(tester, language);
    final l10n = app.l10n;
    await tester.ensureVisible(find.text(l10n.planQuizAdd).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.planQuizAdd).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.planQuizNone), findsOneWidget);
    await app.tap(l10n.quizTextTitle);
    expect(find.text(l10n.quizTextNotice), findsOneWidget);
    await app.type(l10n.quizTextLabel, 'short');
    await app.tap(l10n.quizTextStart);
    expect(
      find.text(l10n.quizTextShort(CoursePlan.minQuizText)),
      findsOneWidget,
    );
    expect(app.plans.texts, isEmpty);

    final text = 'word ' * 50;
    await app.type(l10n.quizTextLabel, text);
    await app.tap(l10n.quizTextStart);
    expect(find.text(l10n.quizTextNothing), findsOneWidget);
    app.plans.nextQuizFailure = const ValidationFailure(
      ValidationReason.quizWriterLimit,
    );
    await app.tap(l10n.quizTextStart);
    expect(find.text(l10n.quizWriterLimit), findsOneWidget);
    app.plans.textQuiz = [_question];
    await app.tap(l10n.quizTextStart);
    expect(find.text(l10n.planQuizFromText), findsOneWidget);
    await app.back();
    expect(find.text(l10n.planQuizCount(1)), findsOneWidget);
    expect(find.text(l10n.planQuizzesMissing(3)), findsOneWidget);
  });

  testInBothLanguages('a failure can be tried again or skipped', (
    tester,
    language,
  ) async {
    final app = await openPlan(
      tester,
      language,
      quizFailure: const OfflineFailure(),
    );
    final l10n = app.l10n;
    expect(find.text(l10n.errorOffline), findsOneWidget);
    expect(find.text(l10n.planQuizzesLeft(5)), findsOneWidget);
    await app.tap(l10n.planSave);
    expect(app.plans.saved, isEmpty);

    app.plans.nextQuizFailure = const OfflineFailure();
    await app.tap(l10n.commonRetry);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.planQuizzesStop);
    expect(find.text(l10n.errorOffline), findsNothing);
    await app.tap(l10n.planSave);
    expect(app.plans.saved, hasLength(1));
  });

  testInBothLanguages('the creator can do without quizzes', (
    tester,
    language,
  ) async {
    final app = await openPlan(tester, language, withQuizzes: false);
    expect(app.plans.quizGroups, isEmpty);
    expect(find.text(app.l10n.planQuizzesOff), findsOneWidget);
    expect(find.text(app.l10n.planQuizzesMissing(5)), findsNothing);
    await app.tap(app.l10n.planSave);
    expect(app.plans.saved, hasLength(1));
  });
}
