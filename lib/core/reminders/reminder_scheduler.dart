import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// A message that the phone shows at a time, also while the app is closed.
typedef Reminder = ({String title, String body, DateTime at});

/// Keeps the reminders on this phone. No server sends them. Tests replace it.
abstract interface class ReminderScheduler {
  /// Asks the user when needed. Returns whether reminders may be shown.
  Future<bool> askPermission();

  /// Forgets the old reminders and keeps these. [channel] is the name that the
  /// phone shows in its settings.
  Future<void> replaceAll(List<Reminder> reminders, {required String channel});
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => PhoneReminderScheduler(),
);

class PhoneReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  /// The permission is asked later, when the user turns reminders on.
  Future<void> _start() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_reminder'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  @override
  Future<bool> askPermission() async {
    await _start();
    final allowed = Platform.isIOS
        ? await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true)
        : await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
    return allowed ?? false;
  }

  @override
  Future<void> replaceAll(
    List<Reminder> reminders, {
    required String channel,
  }) async {
    await _start();
    await _plugin.cancelAll();
    for (final (index, reminder) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: index,
        title: reminder.title,
        body: reminder.body,
        // A moment, which is the same in every time zone.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails('due', channel),
          iOS: const DarwinNotificationDetails(),
        ),
        // A few minutes do not matter, and exact alarms need a permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
