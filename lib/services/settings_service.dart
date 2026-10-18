import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings persisted locally: theme mode and TTS voice options.
class SettingsService {
  SettingsService(this._prefs);

  final SharedPreferences _prefs;

  static const _themeKey = 'ieltspro_theme_mode';
  static const _rateKey = 'ieltspro_tts_rate';
  static const _pitchKey = 'ieltspro_tts_pitch';
  static const _reminderEnabledKey = 'ieltspro_reminder_enabled';
  static const _reminderHourKey = 'ieltspro_reminder_hour';
  static const _reminderMinuteKey = 'ieltspro_reminder_minute';

  /// Notified whenever the theme mode changes; the app root listens to this.
  /// White (light) is the default.
  final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  /// flutter_tts speech rate, 0.0 – 1.0.
  double speechRate = 0.5;

  /// flutter_tts pitch, 0.5 – 2.0.
  double speechPitch = 1.0;

  /// Daily practice reminder.
  bool reminderEnabled = false;
  int reminderHour = 20;
  int reminderMinute = 0;

  Future<void> load() async {
    final modeName = _prefs.getString(_themeKey);
    var mode = ThemeMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => ThemeMode.light,
    );
    // "System" is no longer an option; migrate any old saved value to light.
    if (mode == ThemeMode.system) mode = ThemeMode.light;
    themeMode.value = mode;
    speechRate = _prefs.getDouble(_rateKey) ?? 0.5;
    speechPitch = _prefs.getDouble(_pitchKey) ?? 1.0;
    reminderEnabled = _prefs.getBool(_reminderEnabledKey) ?? false;
    reminderHour = _prefs.getInt(_reminderHourKey) ?? 20;
    reminderMinute = _prefs.getInt(_reminderMinuteKey) ?? 0;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await _prefs.setString(_themeKey, mode.name);
  }

  Future<void> setSpeechRate(double value) async {
    speechRate = value;
    await _prefs.setDouble(_rateKey, value);
  }

  Future<void> setSpeechPitch(double value) async {
    speechPitch = value;
    await _prefs.setDouble(_pitchKey, value);
  }

  Future<void> setReminderEnabled(bool value) async {
    reminderEnabled = value;
    await _prefs.setBool(_reminderEnabledKey, value);
  }

  Future<void> setReminderTime(int hour, int minute) async {
    reminderHour = hour;
    reminderMinute = minute;
    await _prefs.setInt(_reminderHourKey, hour);
    await _prefs.setInt(_reminderMinuteKey, minute);
  }
}
