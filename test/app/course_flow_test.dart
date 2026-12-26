import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/lessons/presentation/lesson_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<TestApp> open(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    return app;
  }

  testInBothLanguages('Home lists courses in their own direction', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    expect(
      tester.widget<Text>(find.text('أساسيات البرمجة')).textDirection,
      TextDirection.rtl,
    );
    expect(find.text(app.l10n.courseBy('badr')), findsOneWidget);
    expect(find.text(app.l10n.courseLessons(1)), findsOneWidget);
    expect(find.text(app.l10n.videoSource), findsWidgets);

    await tester.scrollUntilVisible(find.text('Flutter basics'), 200);
    expect(
      tester.widget<Text>(find.text('Flutter basics')).textDirection,
      TextDirection.ltr,
    );
  });

  testInBothLanguages('watching a lesson completes it and updates everything', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await tester.scrollUntilVisible(find.text('Flutter basics'), 200);
    await app.tap('Flutter basics');
    expect(find.text('A course for beginners.'), findsOneWidget);
    expect(find.text(app.l10n.lessonNext), findsOneWidget);

    await app.tap(app.l10n.courseStart);
    expect(app.player.videoId, 'video-e1');
    expect(app.progress.calls, isEmpty, reason: 'opening is not watching');

    // Half of it, then a skip to the end.
    app.player.play(0, 10);
    app.player.play(19, 20);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonWatched(55)), findsOneWidget);

    app.player.play(10, 19);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonCompleted), findsOneWidget);

    await app.tap(app.l10n.lessonOpenNext);
    expect(app.player.videoId, 'video-e2');
    expect(find.text(app.l10n.lessonCompleted), findsNothing);

    // A lesson opened again shows earlier progress before it plays.
    app.player.play(0, 5);
    await tester.pumpAndSettle();
    await app.back();
    await app.tap(app.l10n.commonContinue);
    expect(find.text(app.l10n.lessonWatchedTime('0:05')), findsOneWidget);

    // Back to the course, which now continues at the second lesson.
    await app.back();
    expect(find.text(app.l10n.lessonCompleted), findsOneWidget);
    expect(find.text(app.l10n.commonContinue), findsOneWidget);

    await app.back();
    await app.tap(app.l10n.navLearning);
    expect(find.text('Flutter basics'), findsOneWidget);
    expect(find.text(app.l10n.learningProgress(1, 3)), findsOneWidget);
  });

  testInBothLanguages('any lesson can be opened without the one before', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await tester.scrollUntilVisible(find.text('Flutter basics'), 200);
    await app.tap('Flutter basics');
    await app.tap('State');
    expect(app.player.videoId, 'video-e3');
    expect(find.text(app.l10n.lessonOpenNext), findsNothing);
  });

  testInBothLanguages('unsaved progress is explained and then saved', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await app.tap('أساسيات البرمجة');
    await app.tap(app.l10n.courseStart);
    app.progress.failures.addAll([
      const OfflineFailure(),
      const OfflineFailure(),
    ]);
    app.player.play(0, 10);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonNotSaved), findsOneWidget);

    await tester.pump(const Duration(seconds: 25));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonNotSaved), findsNothing);
    expect(find.text(app.l10n.lessonWatched(50)), findsOneWidget);
  });

  testInBothLanguages('video problems show a clear message', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await app.tap('أساسيات البرمجة');
    await app.tap('المتغيرات');
    app.player.fail(PlayerProblem.unavailable);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonVideoUnavailable), findsOneWidget);
    expect(find.text(app.l10n.commonRetry), findsNothing);

    app.player.fail(PlayerProblem.notLoaded);
    await tester.pumpAndSettle();
    await app.tap(app.l10n.commonRetry);
    expect(find.text(app.l10n.lessonVideoNotLoaded), findsNothing);
  });

  testInBothLanguages('a course taken offline is explained', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await app.tap('أساسيات البرمجة');
    await app.tap(app.l10n.courseStart);
    app.player.play(0, 20);
    await tester.pumpAndSettle();
    app.courses.unavailable.add('arabic');
    await app.back();
    await app.back();

    // Home still shows the old list, so the course page has to explain.
    await app.tap('أساسيات البرمجة');
    expect(find.text(app.l10n.courseUnavailable), findsOneWidget);
    await app.back();

    await app.tap(app.l10n.navLearning);
    expect(find.text(app.l10n.learningUnavailable), findsOneWidget);
    expect(find.text('أساسيات البرمجة'), findsNothing);
  });

  testInBothLanguages('Home offline can be retried and refreshed', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.nextFailure = const OfflineFailure();
    await app.start();
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    app.courses.courses.addAll(sampleCourses());
    await app.tap(app.l10n.commonRetry);
    expect(find.text('أساسيات البرمجة'), findsOneWidget);

    // A failed refresh keeps the list.
    app.courses.nextFailure = const OfflineFailure();
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('أساسيات البرمجة'), findsOneWidget);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
  });
}
