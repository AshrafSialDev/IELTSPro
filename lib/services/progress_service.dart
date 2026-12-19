import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/practice_session.dart';
import '../models/question.dart';
import '../models/speaking_result.dart';

/// Persists practice history locally with shared_preferences.
/// No account, no cloud — everything stays on the device.
class ProgressService {
  ProgressService(this._prefs);

  final SharedPreferences _prefs;
  static const _sessionsKey = 'ieltspro_sessions_v1';
  static const _rapidBestKey = 'ieltspro_rapidfire_best_v1';

  final List<PracticeSession> _sessions = [];

  Future<void> load() async {
    final raw = _prefs.getString(_sessionsKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List;
      _sessions
        ..clear()
        ..addAll(
          decoded.map(
            (e) => PracticeSession.fromJson(e as Map<String, dynamic>),
          ),
        );
    } catch (_) {
      // Corrupted data: start fresh rather than crash.
      _sessions.clear();
    }
  }

  Future<void> _persist() {
    final raw = jsonEncode(_sessions.map((s) => s.toJson()).toList());
    return _prefs.setString(_sessionsKey, raw);
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> saveQaAttempt({
    required Question question,
    required int durationSeconds,
  }) async {
    _sessions.add(
      PracticeSession(
        id: _newId(),
        type: PracticeType.qa,
        date: DateTime.now(),
        prompt: question.text,
        durationSeconds: durationSeconds,
      ),
    );
    await _persist();
  }

  Future<void> saveSpeakingResult(SpeakingResult result) async {
    if (result.isDemo) return;
    _sessions.add(
      PracticeSession(
        isAiScored: true,
        id: result.id,
        type: PracticeType.speaking,
        date: result.date,
        prompt: result.topicTitle,
        durationSeconds: result.spokenSeconds,
        scorePercent: result.overallPercent,
        band: result.estimatedBand,
      ),
    );
    await _persist();
  }

  List<PracticeSession> get sessions => List.unmodifiable(_sessions);

  Iterable<PracticeSession> get _speakingSessions =>
      _sessions.where((s) => s.type == PracticeType.speaking);

  List<PracticeSession> get scoredSessions =>
      _sessions.where((s) => s.hasVerifiedScore).toList(growable: false);

  bool get isEmpty => _sessions.isEmpty;

  int get totalQaAttempts =>
      _sessions.where((s) => s.type == PracticeType.qa).length;

  int get totalSpeakingSessions => _speakingSessions.length;

  double get averagePercent {
    final sessions = scoredSessions;
    if (sessions.isEmpty) return 0;
    final sum = sessions.fold<int>(0, (a, s) => a + (s.scorePercent ?? 0));
    return sum / sessions.length;
  }

  double get averageBand {
    final sessions = scoredSessions;
    if (sessions.isEmpty) return 0;
    final sum = sessions.fold<double>(0, (a, s) => a + (s.band ?? 0));
    return sum / sessions.length;
  }

  int get bestPercent {
    final sessions = scoredSessions;
    if (sessions.isEmpty) return 0;
    return sessions.map((s) => s.scorePercent ?? 0).reduce(max);
  }

  double get bestBand {
    final sessions = scoredSessions;
    if (sessions.isEmpty) return 0;
    return sessions.map((s) => s.band ?? 0).reduce(max);
  }

  /// Newest first, capped at 10.
  List<PracticeSession> get recentSessions {
    final sorted = List<PracticeSession>.of(_sessions)
      ..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(10).toList();
  }

  /// Best Rapid Fire score (questions answered in 60 seconds), all time.
  int get rapidFireBest => _prefs.getInt(_rapidBestKey) ?? 0;

  Future<void> saveRapidFireScore(int score) async {
    if (score > rapidFireBest) {
      await _prefs.setInt(_rapidBestKey, score);
    }
  }

  Future<void> clear() async {
    _sessions.clear();
    await _prefs.remove(_sessionsKey);
    await _prefs.remove(_rapidBestKey);
  }
}
