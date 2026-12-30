import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  Future<(TestApp, String)> open(
    WidgetTester tester,
    AppLanguage language,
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
    return (app, id);
  }

  testInBothLanguages('a creator sees the numbers and learners of a course', (
    tester,
    language,
  ) async {
    final (app, id) = await open(tester, language);
    app.creator.stats[id] = const CourseStats(
      learners: 12,
      guests: 30,
      startedThisWeek: 4,
      finished: 3,
      certificates: 2,
      entered: 0,
    );
    app.creator.learners[id] = [
      CourseLearner(
        nickname: 'huda_1',
        completedCount: 5,
        lessonCount: 5,
        lastActiveAt: DateTime(2026, 12, 28),
        hasCertificate: true,
      ),
    ];
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    await app.tap(app.l10n.statsTitle);
    final l10n = app.l10n;

    expect(find.text(l10n.statsPrivacy), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text(l10n.statsGuests), findsOneWidget);
    await tester.scrollUntilVisible(find.text('huda_1'), 100);
    expect(find.text('huda_1'), findsOneWidget);
    expect(find.text(l10n.statsLearnerProgress(5, 5)), findsOneWidget);
    expect(find.byTooltip(l10n.statsHasCertificate), findsOneWidget);
  });

  testInBothLanguages('no learners yet, and errors can be retried', (
    tester,
    language,
  ) async {
    final (app, _) = await open(tester, language);
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    app.creator.statsFailure = const OfflineFailure();
    await app.tap(app.l10n.statsTitle);
    expect(find.text(app.l10n.errorOffline), findsWidgets);

    app.creator.statsFailure = null;
    // The numbers and the list each have a Retry button.
    while (find.text(app.l10n.commonRetry).evaluate().isNotEmpty) {
      await tester.tap(find.text(app.l10n.commonRetry).first);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text(app.l10n.statsEmpty),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(app.l10n.statsEmpty), findsOneWidget);
  });

  testInBothLanguages('the hardest questions', (tester, language) async {
    final (app, id) = await open(tester, language);
    app.creator.hardQuestions[id] = [
      (
        prompt: 'What is 2 + 2?',
        lessonTitle: 'Numbers',
        learnerCount: 8,
        wrongPercent: 75,
      ),
    ];
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    await app.tap(app.l10n.statsTitle);
    await tester.scrollUntilVisible(find.text('What is 2 + 2?'), 100);
    expect(find.text('What is 2 + 2?'), findsOneWidget);
    expect(find.textContaining(app.l10n.statsWrong(75, 8)), findsOneWidget);
  });

  testInBothLanguages('a course can be copied', (tester, language) async {
    final (app, id) = await open(tester, language);
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    await app.tap(app.l10n.creatorCopy);
    expect(find.text(app.l10n.creatorCopyBody), findsOneWidget);
    await app.tap(app.l10n.creatorCopyConfirm);
    expect(app.creator.copied, [id]);
    expect(find.text('My course (copy)'), findsOneWidget);
    await app.back();
    expect(find.text('My course'), findsOneWidget);
    expect(find.text('My course (copy)'), findsOneWidget);
  });
}
