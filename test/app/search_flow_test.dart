import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const arabic = 'أساسيات البرمجة';
  const english = 'Flutter basics';

  Future<TestApp> open(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    app.courses.filters.clear();
    return app;
  }

  Future<void> search(TestApp app, String text) async {
    await app.tester.enterText(find.byType(TextField), text);
    // The app waits for a pause in the typing.
    await app.tester.pump(const Duration(seconds: 1));
    await app.tester.pumpAndSettle();
  }

  Future<void> choose(TestApp app, String label) async {
    await app.tester.tap(find.widgetWithText(ChoiceChip, label));
    await app.tester.pumpAndSettle();
  }

  testInBothLanguages('searching asks once and can be cleared', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    for (final text in ['Fl', 'Flut', ' Flutter ']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(app.courses.filters, [(query: 'Flutter', isArabic: null)]);
    expect(find.text(english), findsOneWidget);
    expect(find.text(arabic), findsNothing);

    await search(app, 'nothing like this');
    expect(find.text(app.l10n.searchEmpty), findsOneWidget);
    await tester.tap(find.byTooltip(app.l10n.searchClear));
    await tester.pumpAndSettle();
    expect(find.text(arabic), findsOneWidget);
    expect(find.byTooltip(app.l10n.searchClear), findsNothing);
  });

  testInBothLanguages('the keyboard stays closed after a course', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await tester.tap(find.byType(TextField));
    await search(app, 'Flutter');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text(english));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testInBothLanguages('the language filter works alone and with a search', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    await choose(app, app.l10n.languageEnglish);
    expect(find.text(english), findsOneWidget);
    expect(find.text(arabic), findsNothing);
    await search(app, 'Flutter');
    expect(app.courses.filters.last, (query: 'Flutter', isArabic: false));
    await choose(app, app.l10n.languageArabic);
    expect(find.text(app.l10n.searchEmpty), findsOneWidget);
    await choose(app, app.l10n.filterAll);
    expect(find.text(english), findsOneWidget);
  });

  testInBothLanguages('a search that fails does not show the old list', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    app.courses.nextFailure = const OfflineFailure();
    await search(app, 'Flutter');
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    expect(find.text(arabic), findsNothing);
    await app.tap(app.l10n.commonRetry);
    expect(find.text(english), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget, reason: 'still typed');
  });
}
