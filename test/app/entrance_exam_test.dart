import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const course = Course(
    id: 'gated',
    title: 'Gated course',
    description: '',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    hasEntranceExam: true,
    sections: [
      Section(
        title: 'Only section',
        lessons: [Lesson(id: 'g1', title: 'First video', videoId: 'video-g1')],
      ),
    ],
  );

  Future<void> choose(TestApp app, String label) async {
    final choice = find.text(label);
    await app.tester.ensureVisible(choice);
    await app.tester.pumpAndSettle();
    await app.tester.tap(choice);
    await app.tester.pumpAndSettle();
  }

  testInBothLanguages('lessons open after the entrance exam is passed', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course);
    app.quizzes.add(
      entranceExamKey(course.id),
      sampleQuiz(isArabic: false),
      sampleQuizKey,
    );
    await app.start();
    await app.tap('Gated course');
    final l10n = app.l10n;
    expect(find.text(l10n.entranceTitle), findsOneWidget);
    expect(find.text(l10n.entranceLocked), findsOneWidget);
    expect(find.text('First video'), findsNothing);

    // A wrong answer fails, and no answers are marked right or wrong.
    await choose(app, 'A color');
    await app.tap(l10n.commonNext);
    await choose(app, 'True');
    await app.tap(l10n.quizSubmit);
    expect(find.text(l10n.quizNotPassed), findsOneWidget);
    expect(find.text(l10n.quizYourAnswers), findsNothing);
    expect(find.text('First video'), findsNothing);

    await app.tap(l10n.quizRetry);
    await choose(app, 'A part of the screen');
    await app.tap(l10n.commonNext);
    await choose(app, 'True');
    await app.tap(l10n.quizSubmit);
    expect(find.text(l10n.entranceTitle), findsNothing);
    await tester.scrollUntilVisible(find.text('First video'), 100);
    expect(find.text('First video'), findsOneWidget);
  });

  testInBothLanguages('a creator adds an entrance exam without typed answers', (
    tester,
    language,
  ) async {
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
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    final l10n = app.l10n;
    expect(find.text(l10n.creatorEntranceNone), findsOneWidget);

    await app.tap(l10n.entranceTitle);
    expect(
      find.text(l10n.creatorEntranceIntro(ManagedCourse.entrancePassPercent)),
      findsOneWidget,
    );
    expect(find.text(l10n.creatorAddTyped), findsNothing);
    await app.tap(l10n.creatorAddTrueFalse);
    final field = find.widgetWithText(TextField, l10n.creatorQuestion);
    await tester.enterText(field, 'Do you know the basics?');
    await tester.pumpAndSettle();
    await app.tap('True');
    await app.tap(l10n.commonSave);

    final exam = app.creator.courses[id]!.entranceExam;
    expect(exam.single.prompt, 'Do you know the basics?');
    expect(exam.single.correct, 0);
    expect(find.text(l10n.creatorEntranceCount(1)), findsOneWidget);
  });
}
