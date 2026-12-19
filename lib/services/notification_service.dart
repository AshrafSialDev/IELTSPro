import 'dart:ui';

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
  /// Throws [StateError] when the OS does not actually keep the schedule,
  /// so a silent failure becomes a visible error instead.
  Future<void> scheduleDaily() async {
    await _plugin.cancel(id: _reminderId);
    if (!_settings.reminderEnabled) return;

    final scheduled = _nextOccurrence();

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
          // Monochrome small icon: the launcher icon renders as a blank
          // square on some phones when used as a notification icon.
          icon: 'ic_stat_ieltspro',
          color: Color(0xFF16A34A),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );

    // Verify the OS actually kept it. Some devices/OEM skins silently drop
    // scheduled notifications (battery "optimizations"); without this check
    // the user would wait forever for a reminder that was never queued.
    final pending = await _plugin.pendingNotificationRequests();
    final kept = pending.any((r) => r.id == _reminderId);
    if (!kept) {
      throw StateError(
          'The reminder could not be scheduled on this device. This can '
          'happen when the system blocks background alarms — check battery '
          'optimization settings for IELTSPro.');
    }
  }

  Future<void> cancel() => _plugin.cancel(id: _reminderId);

  /// Shows an immediate test notification. If this appears, the plugin,
  /// channel, icon and OS permission are all fine — and any problem lies
  /// with scheduling/timezone instead.
  Future<void> showTestNotification() async {
    await _plugin.show(
      id: _reminderId + 1,
      title: 'Test notification',
      body: 'If you see this, notifications work — check the reminder time.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Practice reminders',
          channelDescription: 'Daily reminders to practice speaking',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_ieltspro',
          color: Color(0xFF16A34A),
        ),
      ),
    );
  }

  /// Returns the next scheduled reminder, or null when nothing is scheduled.
  /// Used to show the user (and logs) what the OS actually has queued —
  /// this turns a silent scheduling failure into a visible one.
  Future<tz.TZDateTime?> nextScheduledReminder() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final r in pending) {
      if (r.id == _reminderId) {
        // pendingNotificationRequests doesn't expose the date; recompute
        // what scheduleDaily() would have scheduled.
        return _nextOccurrence();
      }
    }
    return null;
  }

  /// What scheduleDaily() targets: the next occurrence of the saved time.
  tz.TZDateTime _nextOccurrence() {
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
    return scheduled;
  }
}
