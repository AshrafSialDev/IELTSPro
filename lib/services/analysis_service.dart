import '../models/speaking_result.dart';

/// Thrown when there is no speech to analyze.
class EmptyTranscriptException implements Exception {
  final String message;
  const EmptyTranscriptException([
    this.message = 'No speech was detected. Please try again.',
  ]);

  @override
  String toString() => message;
}

/// Analyzes a speaking response and produces a [SpeakingResult].
abstract class SpeakingAnalysisService {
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
