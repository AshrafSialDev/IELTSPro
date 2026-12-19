import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ielts_pro/services/progress_service.dart';
import 'package:ielts_pro/services/saved_questions_service.dart';
import 'package:ielts_pro/services/settings_service.dart';

void main() {
  test('saved questions toggle persists ids', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final saved = SavedQuestionsService(prefs);
    await saved.load();

    expect(saved.isSaved('q1'), isFalse);
    await saved.toggle('q1');
    expect(saved.isSaved('q1'), isTrue);
    await saved.toggle('q1');
    expect(saved.isSaved('q1'), isFalse);
  });

  test('reminder settings persist', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsService(prefs);
    await settings.load();

    expect(settings.reminderEnabled, isFalse);
    await settings.setReminderEnabled(true);
    await settings.setReminderTime(8, 30);

    final reloaded = SettingsService(prefs);
    await reloaded.load();
    expect(reloaded.reminderEnabled, isTrue);
    expect(reloaded.reminderHour, 8);
    expect(reloaded.reminderMinute, 30);
  });

  test('rapid fire best only increases', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final progress = ProgressService(prefs);

    expect(progress.rapidFireBest, 0);
    await progress.saveRapidFireScore(5);
    expect(progress.rapidFireBest, 5);
    await progress.saveRapidFireScore(3);
    expect(progress.rapidFireBest, 5);
    await progress.saveRapidFireScore(7);
    expect(progress.rapidFireBest, 7);
  });
}
