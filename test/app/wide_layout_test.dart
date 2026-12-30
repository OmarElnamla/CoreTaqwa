import 'package:coretaqwa/core/widgets/course_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Tablets, and phones held sideways.
void main() {
  testInBothLanguages('a wide screen shows more side by side', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    app.courses.courses.addAll(sampleCourses());
    app.quizzes.add('a1', sampleQuiz(isArabic: true), sampleQuizKey);
    await app.start(onboardingDone: false);
    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.onboardingStart);
    expect(find.byType(NavigationBar), findsOneWidget);

    for (final size in const [Size(1180, 820), Size(852, 393)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);
      // The tabs are at the start: on the right in Arabic.
      final rail = tester.getCenter(find.byType(NavigationRail)).dx;
      expect(
        rail > size.width / 2,
        app.directionOf(find.byType(Scaffold)) == TextDirection.rtl,
      );
    }
    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    // Two courses next to each other.
    final rows = find.byType(CourseRow);
    expect(tester.getTopLeft(rows.first).dy, tester.getTopLeft(rows.last).dy);

    // What the course is, next to its lessons.
    await app.tap('أساسيات البرمجة');
    final title = tester.getCenter(find.text('أساسيات البرمجة').last);
    final lesson = tester.getCenter(find.text('المتغيرات'));
    expect((title.dx - lesson.dx).abs(), greaterThan(300));

    // The video goes on, and the answer stays, when the device is turned.
    await app.tap(app.l10n.courseStart);
    await app.tap('لون');
    final player = tester.element(find.byKey(const ValueKey(0)));
    tester.view.physicalSize = const Size(820, 1180);
    await tester.pumpAndSettle();
    expect(tester.element(find.byKey(const ValueKey(0))), same(player));
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      isNotNull,
    );
  });

  testInBothLanguages('very large text keeps the phone layout', (
    tester,
    language,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final app = TestApp(tester, language);
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    tester.view.physicalSize = const Size(1180, 820);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
  });
}
