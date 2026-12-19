import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ielts_pro/services/progress_service.dart';
import 'package:ielts_pro/services/saved_questions_service.dart';

void main() {
  test('clear progress removes sessions AND rapid fire best', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final progress = ProgressService(prefs);

    await progress.saveRapidFireScore(7);
    expect(progress.rapidFireBest, 7);

    await progress.clear();
    expect(progress.rapidFireBest, 0);
    expect(progress.isEmpty, isTrue);
  });

  test('clear saved questions removes all bookmarks', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final saved = SavedQuestionsService(prefs);
    await saved.load();

    await saved.toggle('q1');
    await saved.toggle('q2');
    expect(saved.isSaved('q1'), isTrue);

    await saved.clear();
    expect(saved.isSaved('q1'), isFalse);
    expect(saved.savedIds.value, isEmpty);
  });
}
