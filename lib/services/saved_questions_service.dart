import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bookmarked Q&A questions, persisted locally.
class SavedQuestionsService {
  SavedQuestionsService(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'ieltspro_saved_questions_v1';

  /// Notified whenever the saved set changes; bookmark icons listen to this.
  final ValueNotifier<Set<String>> savedIds = ValueNotifier(<String>{});

  Future<void> load() async {
    savedIds.value = (_prefs.getStringList(_key) ?? []).toSet();
  }

  bool isSaved(String id) => savedIds.value.contains(id);

  Future<void> toggle(String id) async {
    final next = Set<String>.of(savedIds.value);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    savedIds.value = next;
    await _prefs.setStringList(_key, next.toList());
  }

  /// Deletes all saved questions. Called from "Clear progress".
  Future<void> clear() async {
    savedIds.value = <String>{};
    await _prefs.remove(_key);
  }
}
