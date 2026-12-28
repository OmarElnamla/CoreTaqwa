import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

const _questions = [
  Question(id: 't1', prompt: 'لماذا نتعلم؟', choices: [], isTyped: true),
  Question(id: 't2', prompt: 'ماذا بعد؟', choices: [], isTyped: true),
];

Quiz _quiz({TypedAttempt? attempt}) => Quiz(
  passPercent: 70,
  isPassed: attempt?.isPassed ?? false,
  questions: _questions,
  attempt: attempt,
);

void main() {
  testInBothLanguages('typed answers wait and are marked later', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    final l10n = app.l10n;
    app.courses.courses.addAll(sampleCourses());
    app.quizzes.add('a1', _quiz(), const {});
    await app.start();
    await app.tap('أساسيات البرمجة');
    await app.tap(l10n.courseStart);

    // The lesson page builds only what is near the screen.
    Future<void> reveal(String text) => tester.scrollUntilVisible(
      find.text(text),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    bool isOn(String label) => tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, label))
        .enabled;
    await reveal(l10n.quizType);
    await app.type(l10n.quizTypedAnswer, '   ');
    expect(isOn(l10n.commonNext), isFalse);
    await app.type(l10n.quizTypedAnswer, 'لنفهم');
    await app.tap(l10n.commonNext);
    // The next question has its own empty field.
    expect(find.text('لنفهم'), findsNothing);
    await app.type(l10n.quizTypedAnswer, 'نعمل');
    await app.tap(l10n.commonPrevious);
    expect(find.text('لنفهم'), findsOneWidget);
    await app.tap(l10n.commonNext);
    await app.tap(l10n.quizSubmit);

    expect(app.quizzes.submitted.single, {'t1': 'لنفهم', 't2': 'نعمل'});
    expect(find.text(l10n.quizWaitingTitle), findsOneWidget);
    await reveal('نعمل');
    expect(find.text(l10n.quizUnmarked), findsWidgets);
    expect(find.text(l10n.quizRetry), findsNothing);

    app.quizzes.replace(
      'a1',
      _quiz(
        attempt: const TypedAttempt(
          scorePercent: 50,
          isPassed: false,
          answers: [
            GivenAnswer(prompt: 'لماذا نتعلم؟', text: 'لنفهم', isRight: true),
            GivenAnswer(prompt: 'ماذا بعد؟', text: 'نعمل', isRight: false),
          ],
        ),
      ),
    );
    await app.tap(l10n.applyCheck);
    expect(find.text(l10n.quizScore(50)), findsOneWidget);
    await app.tap(l10n.quizRetry);
    await reveal(l10n.quizType);
    expect(find.text(l10n.quizQuestionNumber(1, 2)), findsOneWidget);
  });

  testInBothLanguages('a creator marks typed answers', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    final l10n = app.l10n;
    app.profiles.nicknames['member-id'] = 'member';
    app.creator
      ..approve('member-id')
      ..toMark.add(
        const AttemptToMark(
          id: 'attempt',
          courseTitle: 'My course',
          lessonTitle: 'Typed quiz',
          isArabic: false,
          answers: [
            TypedAnswer(position: 0, prompt: 'Why?', text: 'Because'),
            TypedAnswer(position: 2, prompt: 'When?', text: 'Now'),
          ],
        ),
      );
    await app.start();
    await app.tap(l10n.navCreate);
    expect(find.text(l10n.markingCount(1)), findsOneWidget);
    await app.tap(l10n.markingTitle);
    expect(find.text('Because'), findsOneWidget);

    Future<void> mark(int index, String label) async {
      final button = find.text(label).at(index);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    bool canSave() => tester
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, l10n.markingSave),
        )
        .enabled;
    await mark(0, l10n.quizRight);
    expect(canSave(), isFalse);
    await mark(1, l10n.quizWrong);
    expect(canSave(), isTrue);

    // The marks survive a lost connection.
    app.creator.nextFailure = const OfflineFailure();
    await app.tap(l10n.markingSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.markingSave);
    expect(app.creator.marks, {
      'attempt': {0: true, 2: false},
    });
    expect(find.text(l10n.markingEmpty), findsOneWidget);
    expect(find.text(l10n.markingSaved), findsOneWidget);
  });

  testInBothLanguages('a creator adds a question with a typed answer', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    final l10n = app.l10n;
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', isArabic: false),
    );
    await app.creator.addSection(id, 'First section');
    await app.creator.addLesson(
      app.creator.courses[id]!.sections.single.id,
      const LessonDetails(title: 'Typed quiz', videoId: null),
    );
    await app.start();
    await app.tap(l10n.navCreate);
    await app.tap('My course');
    await app.tap('Typed quiz');
    await app.tap(l10n.creatorEditQuiz);
    await app.tap(l10n.creatorAddTyped);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorQuestionNoPrompt), findsOneWidget);
    await app.type(l10n.creatorQuestion, 'Why?');
    await app.tap(l10n.commonSave);
    final quiz =
        app.creator.courses[id]!.sections.single.lessons.single.quiz.single;
    expect(quiz.type, QuestionType.typed);
    expect(quiz.prompt, 'Why?');
  });
}
