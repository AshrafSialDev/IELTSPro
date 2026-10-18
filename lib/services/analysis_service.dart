import '../core/constants.dart';
import '../models/speaking_result.dart';

/// Thrown when there is no speech to analyze.
class EmptyTranscriptException implements Exception {
  final String message;
  const EmptyTranscriptException(
      [this.message = 'No speech was detected. Please try again.']);

  @override
  String toString() => message;
}

/// Analyzes a speaking response and produces a [SpeakingResult].
///
/// This is an abstract interface on purpose: the UI depends only on this
/// contract, so a real AI/API implementation can replace the demo one later
/// by writing a single new class and wiring it in the service locator.
/// Nothing in the screens needs to change.
abstract class SpeakingAnalysisService {
  /// Human-readable name shown in the UI, e.g. "Demo analysis".
  String get displayName;

  /// True when results are illustrative rather than from a real AI.
  bool get isDemo;

  Future<SpeakingResult> analyze({
    required String topicTitle,
    required int targetSeconds,
    required int spokenSeconds,
    required String transcript,
  });
}

/// Demo implementation: scores are computed from transparent, documented
/// heuristics over the transcript (pace, filler ratio, vocabulary variety,
/// linking words, time coverage) — NOT from a real AI model.
///
/// Every result this class produces has [SpeakingResult.isDemo] set to true,
/// and the result screen labels it "Demo analysis" so it is never mistaken
/// for a real assessment.
class MockSpeakingAnalysisService implements SpeakingAnalysisService {
  @override
  String get displayName => 'Demo analysis';

  @override
  bool get isDemo => true;

  /// Maps an overall percentage to the nearest IELTS-style half band.
  static double bandForPercent(int percent) {
    if (percent >= 90) return 8.5;
    if (percent >= 82) return 8.0;
    if (percent >= 75) return 7.5;
    if (percent >= 68) return 7.0;
    if (percent >= 60) return 6.5;
    if (percent >= 52) return 6.0;
    if (percent >= 44) return 5.5;
    if (percent >= 36) return 5.0;
    return 4.5;
  }

  @override
  Future<SpeakingResult> analyze({
    required String topicTitle,
    required int targetSeconds,
    required int spokenSeconds,
    required String transcript,
  }) async {
    final clean = transcript.trim();
    if (clean.isEmpty) throw const EmptyTranscriptException();

    // Simulate processing time so the "Analyzing..." state is visible.
    await Future.delayed(const Duration(seconds: 2));

    final words = _tokenize(clean);
    final wordCount = words.length;
    final minutes = spokenSeconds / 60.0;
    final wpm = minutes > 0 ? wordCount / minutes : 0.0;

    final fillerCounts = _countFillers(clean.toLowerCase());
    final totalFillers = fillerCounts.values.fold(0, (a, b) => a + b);
    final fillerRatio = wordCount > 0 ? totalFillers / wordCount : 0.0;

    final repeated = _repeatedWords(words);
    final uniqueRatio = wordCount > 0 ? words.toSet().length / wordCount : 0.0;
    final linkingUsed = _countLinking(clear: clean.toLowerCase());
    final coverage =
        targetSeconds > 0 ? (spokenSeconds / targetSeconds).clamp(0.0, 1.0) : 0.0;

    // --- Heuristic category scores (demo only, documented above). ---
    final fluency = _clampScore(
        88 - (wpm - 130).abs() * 0.25 - fillerRatio * 260 - (1 - coverage) * 28);
    final vocabulary =
        _clampScore(52 + uniqueRatio * 55 + linkingUsed * 2.2 - fillerRatio * 60);
    final grammar =
        _clampScore(66 + linkingUsed * 1.8 + uniqueRatio * 12 - fillerRatio * 80);
    final pronunciation = _clampScore(80 -
        (wpm - 130).abs() * 0.18 -
        fillerRatio * 120 -
        (1 - coverage) * 18);

    final overall =
        (fluency * 0.30 + vocabulary * 0.25 + grammar * 0.25 + pronunciation * 0.20)
            .round();

    return SpeakingResult(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      date: DateTime.now(),
      topicTitle: topicTitle,
      targetSeconds: targetSeconds,
      spokenSeconds: spokenSeconds,
      transcript: clean,
      overallPercent: overall,
      estimatedBand: bandForPercent(overall),
      categories: [
        CategoryScore(name: 'Fluency', percent: fluency),
        CategoryScore(name: 'Vocabulary', percent: vocabulary),
        CategoryScore(name: 'Grammar', percent: grammar),
        CategoryScore(name: 'Pronunciation', percent: pronunciation),
      ],
      wordCount: wordCount,
      fillerCounts: fillerCounts,
      repeatedWords: repeated,
      suggestions: _suggestions(
        fillerCounts: fillerCounts,
        fillerRatio: fillerRatio,
        repeated: repeated,
        linkingUsed: linkingUsed,
        coverage: coverage,
        wpm: wpm,
      ),
      isDemo: true,
    );
  }

  // ---------- helpers ----------

  static int _clampScore(double value) => value.round().clamp(35, 97);

  static List<String> _tokenize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-z'\s]"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  static Map<String, int> _countFillers(String lowerText) {
    final counts = <String, int>{};
    final tokens = _tokenize(lowerText);
    for (final filler in AppConstants.fillerWords) {
      int count;
      if (filler.contains(' ')) {
        count = RegExp('\\b${RegExp.escape(filler)}\\b')
            .allMatches(lowerText)
            .length;
      } else {
        count = tokens.where((t) => t == filler).length;
      }
      if (count > 0) counts[filler] = count;
    }
    return counts;
  }

  static Map<String, int> _repeatedWords(List<String> words) {
    final freq = <String, int>{};
    for (final w in words) {
      if (w.length <= 2) continue;
      if (AppConstants.stopWords.contains(w)) continue;
      if (AppConstants.fillerWords.contains(w)) continue;
      freq[w] = (freq[w] ?? 0) + 1;
    }
    final entries = freq.entries.where((e) => e.value >= 3).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries.take(5)) e.key: e.value};
  }

  static int _countLinking({required String clear}) {
    var total = 0;
    for (final word in AppConstants.linkingWords) {
      total += RegExp('\\b${RegExp.escape(word)}\\b').allMatches(clear).length;
    }
    return total;
  }

  static List<String> _suggestions({
    required Map<String, int> fillerCounts,
    required double fillerRatio,
    required Map<String, int> repeated,
    required int linkingUsed,
    required double coverage,
    required double wpm,
  }) {
    final tips = <String>[];

    if (fillerRatio > 0.04 && fillerCounts.isNotEmpty) {
      final top = (fillerCounts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value)))
          .take(2)
          .map((e) => '"${e.key}"')
          .join(' and ');
      tips.add(
          'Reduce repeated filler words like $top — a short silent pause sounds more confident.');
    }
    if (repeated.isNotEmpty) {
      final top = repeated.keys.take(2).map((w) => '"$w"').join(' and ');
      tips.add(
          'Try to use more varied vocabulary — you repeated $top several times.');
    }
    if (linkingUsed < 3) {
      tips.add(
          'Try connecting your ideas with linking words such as however, moreover, or for example.');
    }
    if (coverage < 0.7) {
      tips.add(
          'Try to speak for the full time — developing each point a little more gives a stronger answer.');
    } else if (wpm < 90) {
      tips.add(
          'Try speaking at a steadier pace — a slightly faster rhythm will sound more fluent.');
    } else if (wpm > 170) {
      tips.add(
          'Slow down slightly — clear pronunciation matters more than speed.');
    }
    if (tips.isEmpty) {
      tips.add(
          'Strong answer — keep practicing daily to make this level automatic.');
    } else {
      tips.add('Good effort — short daily practice builds fluency fastest.');
    }
    return tips.take(5).toList();
  }
}
