import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/reminders/reminder_scheduler.dart';
import '../../../core/settings/language.dart';
import '../../../core/settings/settings_store.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/study_repository.dart';
import '../domain/reminder_time.dart';

/// Whether this phone reminds of finish days. Off until the user turns it on.
final reminderControllerProvider = NotifierProvider<ReminderController, bool>(
  ReminderController.new,
);

/// Keeps the reminders of the phone up to date while the app is open: at the
/// start, for another user, and when the user leaves the app, because they may
/// have finished something.
class ReminderController extends Notifier<bool> {
  /// Counts up, so that only the latest of two updates is used.
  var _round = 0;

  @override
  bool build() {
    ref.listen(authControllerProvider, (old, status) {
      if (old?.userId != status.userId) unawaited(_update());
    });
    final lifecycle = AppLifecycleListener(onHide: () => unawaited(_update()));
    ref.onDispose(lifecycle.dispose);
    final isOn =
        ref.watch(settingsStoreProvider).read(SettingKey.reminders) == 'true';
    if (isOn) Future.microtask(_update);
    return isOn;
  }

  /// Returns false when the phone does not allow reminders.
  Future<bool> turn({required bool on}) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (on && !await scheduler.askPermission()) return false;
    state = on;
    await ref
        .read(settingsStoreProvider)
        .write(SettingKey.reminders, on ? 'true' : 'false');
    if (on) {
      await _update();
    } else {
      _round++;
      await scheduler.replaceAll(const [], channel: _texts.remindersTitle);
    }
    return true;
  }

  AppLocalizations get _texts =>
      lookupAppLocalizations(ref.read(languageProvider).locale);

  Future<void> _update() async {
    if (!ref.mounted || !state) return;
    final status = ref.read(authControllerProvider);
    // Nobody knows yet who uses the app.
    if (status is Restoring) return;
    final round = ++_round;
    final scheduler = ref.read(reminderSchedulerProvider);
    final l10n = _texts;
    try {
      final items = status.userId == null
          ? const <Never>[]
          : await ref.read(studyRepositoryProvider).fetchDue();
      if (!ref.mounted || round != _round) return;
      final now = DateTime.now();
      await scheduler.replaceAll([
        for (final item in items)
          if (reminderTime(item.dueAt, now) case final time?)
            (
              title: item.lessonTitle,
              body: time.isDayBefore
                  ? l10n.reminderTomorrow(item.courseTitle)
                  : l10n.reminderToday(item.courseTitle),
              at: time.at,
            ),
      ], channel: l10n.remindersTitle);
    } on AppFailure {
      // Offline: the reminders from last time stay.
    }
  }
}
