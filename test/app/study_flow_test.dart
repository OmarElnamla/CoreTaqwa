import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:coretaqwa/features/study/domain/study.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

Mistake _mistake(String id) => Mistake(
  question: Question(
    id: id,
    prompt: 'Question $id',
    choices: [
      AnswerChoice(id: '$id-a', label: 'Good $id'),
      AnswerChoice(id: '$id-b', label: 'Bad $id'),
    ],
  ),
  courseTitle: 'A course',
  lessonTitle: 'A lesson',
  isArabic: false,
);

void main() {
  Future<TestApp> open(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    for (final id in ['q1', 'q2']) {
      app.study.mistakes.add(_mistake(id));
      app.study.right[id] = '$id-a';
    }
    app.study.streak = (days: 5, isToday: true);
    await app.start();
    return app;
  }

  testInBothLanguages('mistakes can be practised until they are right', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.navLearning);
    expect(find.text(l10n.streakDays(5)), findsOneWidget);
    expect(find.text(l10n.practiceCount(2)), findsOneWidget);

    await app.tap(l10n.practiceTitle);
    await app.tap('Bad q1');
    await app.tap(l10n.practiceCheck);
    expect(find.text(l10n.practiceWrong), findsOneWidget);
    await app.tap(l10n.practiceAgain);
    await app.tap('Good q1');
    await app.tap(l10n.practiceCheck);
    expect(find.text(l10n.practiceRight), findsOneWidget);
    await app.tap(l10n.practiceNext);

    expect(find.text('Question q2'), findsOneWidget);
    await app.tap(l10n.practiceSkip);
    expect(find.text(l10n.practiceLearned(1, 2)), findsOneWidget);
    await app.tap(l10n.practiceClose);
    expect(find.text(l10n.practiceCount(1)), findsOneWidget);
  });

  testInBothLanguages('nothing to practise, no streak, and errors', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    app.study.failure = const OfflineFailure();
    await app.tap(l10n.navLearning);
    // My Learning still works, only without the numbers.
    expect(find.text(l10n.practiceTitle), findsOneWidget);
    expect(find.text(l10n.learningEmpty), findsOneWidget);
    expect(find.text(l10n.streakDays(5)), findsNothing);
    await app.tap(l10n.practiceTitle);
    expect(find.text(l10n.commonRetry), findsOneWidget);

    app.study
      ..failure = null
      ..mistakes.clear()
      ..streak = (days: 0, isToday: false);
    await app.tap(l10n.commonRetry);
    expect(find.text(l10n.practiceEmpty), findsOneWidget);
    await app.back();
    await app.refresh();
    expect(find.text(l10n.streakNone), findsOneWidget);
  });

  testInBothLanguages('a note is written below a lesson and found again', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    await app.scrollTo('Flutter basics');
    await app.tap('Flutter basics');
    await app.tap(l10n.courseStart);
    await tester.scrollUntilVisible(
      find.text(l10n.noteAdd),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await app.tap(l10n.noteAdd);
    await app.type(l10n.noteTitle, 'Remember this');

    // A failure keeps the text.
    app.study.failure = const OfflineFailure();
    await app.tap(l10n.noteSave);
    expect(find.text('Remember this'), findsOneWidget);
    // Leaving would lose it, so the app asks first.
    await app.back();
    expect(find.text(l10n.unsavedTitle), findsOneWidget);
    await app.tap(l10n.commonCancel);

    app.study.failure = null;
    await app.tap(l10n.noteSave);
    expect(find.text(l10n.noteEdit), findsOneWidget);
    await app.back();
    await app.back();

    await app.tap(l10n.navLearning);
    await app.tap(l10n.notesTitle);
    expect(find.text('Remember this'), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.commonDelete));
    await tester.pumpAndSettle();
    await app.tap(l10n.commonDelete);
    expect(find.text(l10n.notesEmpty), findsOneWidget);
    expect(app.study.notes, isEmpty);
  });
}
