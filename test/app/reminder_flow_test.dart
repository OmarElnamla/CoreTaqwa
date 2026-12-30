import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/study/domain/reminder_time.dart';
import 'package:coretaqwa/features/study/domain/study.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  test('a reminder comes the evening before, or 3 hours before', () {
    final due = DateTime(2027, 1, 10, 12);
    expect(reminderTime(due, DateTime(2027, 1, 8)), (
      at: DateTime(2027, 1, 9, 18),
      isDayBefore: true,
    ));
    expect(reminderTime(due, DateTime(2027, 1, 9, 20)), (
      at: DateTime(2027, 1, 10, 9),
      isDayBefore: false,
    ));
    expect(reminderTime(due, DateTime(2027, 1, 10, 10)), isNull);
  });

  testInBothLanguages('reminders are off until the user turns them on', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.study.due.add(
      DueItem(
        lessonId: 'l',
        lessonTitle: 'Chapter 1',
        courseTitle: 'Numbers',
        dueAt: DateTime.now().add(const Duration(days: 5)),
      ),
    );
    await app.start();
    final l10n = app.l10n;
    expect(app.reminders.reminders, isNull);
    await app.tap(l10n.navProfile);

    app.reminders.isAllowed = false;
    await app.tap(l10n.remindersTitle);
    expect(find.text(l10n.remindersDenied), findsOneWidget);
    expect(app.settings.values[SettingKey.reminders], isNull);

    app.reminders.isAllowed = true;
    await app.tap(l10n.remindersTitle);
    final reminder = app.reminders.reminders!.single;
    expect(reminder.title, 'Chapter 1');
    expect(reminder.body, l10n.reminderTomorrow('Numbers'));

    // Leaving the app without a connection keeps them.
    void leave() {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
    }

    app.study.failure = const OfflineFailure();
    leave();
    await tester.pumpAndSettle();
    expect(app.reminders.reminders, hasLength(1));

    // Finished in the meantime.
    app.study
      ..failure = null
      ..due.clear();
    leave();
    await tester.pumpAndSettle();
    expect(app.reminders.reminders, isEmpty);

    await app.tap(l10n.remindersTitle);
    expect(app.settings.values[SettingKey.reminders], 'false');
  });
}
