import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings persisted locally: theme mode and TTS voice options.
class SettingsService {
  SettingsService(this._prefs);

  final SharedPreferences _prefs;

  String get devUrl => _prefs.getString('ieltspro_dev_url') ?? '';
  Future<void> setDevUrl(String url) async {
    await _prefs.setString('ieltspro_dev_url', url);
  }

  String get displayName => _prefs.getString('learner_name') ?? '';
  double? get targetBand => _prefs.getDouble('target_band');
  int get dailyGoal => _prefs.getInt('daily_goal') ?? 1;

  Future<void> saveProfile(String name, double? band, int goal) async {
    await _prefs.setString('learner_name', name.trim());
    if (band == null) {
      await _prefs.remove('target_band');
    } else {
      await _prefs.setDouble('target_band', band);
    }
    await _prefs.setInt('daily_goal', goal.clamp(1, 100));
  }

  static const _activityKey = 'ieltspro_module_activity';
  static const modules = ['writing', 'reading', 'listening', 'mock'];
  List<({String module, String description, DateTime date})> get activities {
    final logs = <({String module, String description, DateTime date})>[];
    for (final row in _prefs.getStringList(_activityKey) ?? <String>[]) {
      try {
        final entry = jsonDecode(row);
        if (entry case {
          'module': String module,
          'description': String description,
          'date': int date,
        }) {
          logs.add((
            module: module,
            description: description,
            date: DateTime.fromMillisecondsSinceEpoch(date),
          ));
        }
      } on FormatException {
        continue;
      }
    }
    return logs;
  }

  Future<void> recordActivity(String module, String description) async {
    final row = jsonEncode({
      'module': module,
      'description': description,
      'date': DateTime.now().millisecondsSinceEpoch,
    });
    await _prefs.setStringList(_activityKey, [
      row,
      ...?_prefs.getStringList(_activityKey),
    ]);
  }

  Future<void> clearActivities() async {
    await _prefs.remove(_activityKey);
    for (final module in modules) {
      await _prefs.remove('ieltspro_practice_v1_$module');
    }
  }

  String? get unfinishedModule {
    String? result;
    int latest = 0;
    for (final module in modules) {
      try {
        final draft = jsonDecode(
          _prefs.getString('ieltspro_practice_v1_$module') ?? 'null',
        );
        if (draft case {'done': false, 'edited': int edited}
            when edited > latest) {
          latest = edited;
          result = module;
        }
      } on FormatException {
        continue;
      }
    }
    return result;
  }

  static const _themeKey = 'ieltspro_theme_mode';
  static const _rateKey = 'ieltspro_tts_rate';
  static const _pitchKey = 'ieltspro_tts_pitch';
  static const _reminderEnabledKey = 'ieltspro_reminder_enabled';
  static const _reminderHourKey = 'ieltspro_reminder_hour';
  static const _reminderMinuteKey = 'ieltspro_reminder_minute';

  /// Notified whenever the theme mode changes; the app root listens to this.
  /// White (light) is the default.
  final ValueNotifier<ThemeMode> themeMode = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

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
