import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const english = 'Flutter basics';
  const started = LessonProgress(isStarted: true, watchedSeconds: 30);
  const done = LessonProgress(
    isStarted: true,
    isWatched: true,
    isCompleted: true,
  );

  Future<TestApp> open(
    WidgetTester tester,
    AppLanguage language, {
    Map<String, LessonProgress> progress = const {},
    AppFailure? startedFailure,
  }) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    app.progress.saved.addAll(progress);
    app.courses.startedFailure = startedFailure;
    await app.start();
    return app;
  }

  Finder continueBar(TestApp app) => find.ancestor(
    of: find.text(app.l10n.commonContinue),
    matching: find.byType(InkWell),
  );

  testInBothLanguages('Continue opens the course that was started', (
    tester,
    language,
  ) async {
    final app = await open(tester, language, progress: {'e1': started});
    expect(continueBar(app), findsOneWidget);
    expect(
      find.descendant(of: continueBar(app), matching: find.text(english)),
      findsOneWidget,
    );
    expect(find.text(app.l10n.homeAllCourses), findsOneWidget);

    await tester.tap(continueBar(app));
    await tester.pumpAndSettle();
    expect(find.text('Widgets'), findsWidgets, reason: 'the course page');
  });

  testInBothLanguages('Continue is hidden when nothing was started', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    expect(continueBar(app), findsNothing);
    expect(find.text(english), findsOneWidget);
  });

  testInBothLanguages('Continue is hidden when the course is complete', (
    tester,
    language,
  ) async {
    final app = await open(
      tester,
      language,
      progress: {
        'e1': done,
        'e2': done,
        for (final lesson in sampleCourses()[1].lessons) lesson.id: done,
      },
    );
    expect(continueBar(app), findsNothing);
  });

  testInBothLanguages('Continue is hidden when My Learning fails', (
    tester,
    language,
  ) async {
    final app = await open(
      tester,
      language,
      progress: {'e1': started},
      startedFailure: const OfflineFailure(),
    );
    expect(continueBar(app), findsNothing);
    expect(find.text(english), findsOneWidget);
    expect(find.text(app.l10n.errorOffline), findsNothing);
  });

  testInBothLanguages('a search hides Continue and the heading', (
    tester,
    language,
  ) async {
    final app = await open(tester, language, progress: {'e1': started});
    await tester.enterText(find.byType(TextField), 'Flutter');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(continueBar(app), findsNothing);
    expect(find.text(app.l10n.homeAllCourses), findsNothing);
    expect(find.text(english), findsOneWidget);

    await tester.tap(find.byTooltip(app.l10n.searchClear));
    await tester.pumpAndSettle();
    expect(continueBar(app), findsOneWidget);
    expect(find.text(app.l10n.homeAllCourses), findsOneWidget);
  });
}
