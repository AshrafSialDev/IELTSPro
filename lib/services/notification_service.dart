import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'settings_service.dart';

/// Daily practice reminders via local notifications.
///
/// Uses inexact scheduling so no exact-alarm permission is needed, and the
/// reminder is re-registered on every app start (covers device reboots).
class NotificationService {
  NotificationService(this._settings);

  final SettingsService _settings;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _reminderId = 1001;
  static const _channelId = 'ieltspro_reminders';

  Future<void> init() async {
    tz.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Keep the default location if the device zone can't be read.
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: android);
    await _plugin.initialize(settings: initSettings);
  }

  /// Android 13+ needs runtime permission for notifications.
  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// Schedules (or re-schedules) the daily reminder at the saved time.
  /// Does nothing when reminders are disabled.
  Future<void> scheduleDaily() async {
    await _plugin.cancel(id: _reminderId);
    if (!_settings.reminderEnabled) return;

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      _settings.reminderHour,
      _settings.reminderMinute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _reminderId,
      title: 'Time to practice speaking',
      body: 'A few minutes a day builds fluency — answer a question or '
          'take a speaking challenge.',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Practice reminders',
          channelDescription: 'Daily reminders to practice speaking',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancel() => _plugin.cancel(id: _reminderId);
}
