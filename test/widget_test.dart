import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:ielts_pro/services/ai_analysis_service.dart';
import 'package:ielts_pro/services/chat_backend.dart';
import 'package:ielts_pro/services/progress_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/core/format.dart';
import 'package:ielts_pro/services/analysis_service.dart';
import 'package:ielts_pro/services/question_service.dart';

class _ScoringFixture implements ChatBackend {
  const _ScoringFixture({this.invalid = false, this.unavailable = false});
  final bool invalid;
  final bool unavailable;

  @override
  String get displayLabel => 'Fixture';

  @override
  Future<String> chat({
    required List<Map<String, String>> messages,
    bool jsonMode = false,
    double temperature = 0.7,
    int maxTokens = 600,
  }) async {
    expect(jsonMode, isTrue);
    if (unavailable) throw const ChatBackendException('Offline');
    return jsonEncode({
      'fluency': 6.5,
      'lexical': 7,
      'grammar': 6,
      'strength': 'Clear examples',
      'feedback': invalid ? [] : ['Vary your sentence structure.'],
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('QuestionService', () {
    final service = QuestionService();

    test('randomQuestion returns questions from the requested topic', () {
      for (var i = 0; i < 20; i++) {
        final q = service.randomQuestion(topic: 'Travel');
        expect(q.topic, 'Travel');
        expect(q.text.isNotEmpty, isTrue);
      }
    });

    test('randomQuestion exclude avoids immediate repeats', () {
      final first = service.randomQuestion();
      for (var i = 0; i < 20; i++) {
        final next = service.randomQuestion(exclude: first);
        expect(next.id, isNot(equals(first.id)));
      }
    });

    test('randomTopic returns topics with supporting points', () {
      final topic = service.randomTopic();
      expect(topic.title.isNotEmpty, isTrue);
      expect(topic.points.length, 4);
    });
  });

  group('AI speaking estimates', () {
    final service = AiSpeakingAnalysisService(
      () async => const _ScoringFixture(),
    );

    test('the live service reports AI scoring', () {
      expect(service.isDemo, isFalse);
      expect(service.displayName, isNotEmpty);
    });

    test('analyze produces a complete result from a transcript', () async {
      const transcript =
          'I would like to talk about my favorite hobby which is reading books '
          'because however moreover for example I enjoy stories. I read every '
          'day and I learn new words. Reading helps me relax and I love it.';
      final result = await service.analyze(
        topicTitle: 'Describe a hobby you enjoy.',
        targetSeconds: 120,
        spokenSeconds: 90,
        transcript: transcript,
      );

      expect(result.isDemo, isFalse);
      expect(result.overallPercent, inInclusiveRange(35, 97));
      expect(result.categories.length, 3);
      expect(result.wordCount, greaterThan(0));
      expect(result.suggestions.isNotEmpty, isTrue);
      expect(result.estimatedBand, 6.5);

      // Version 1 history stored no indication of demo vs live scores.
      SharedPreferences.setMockInitialValues({
        'ieltspro_sessions_v1': jsonEncode([
          {
            'id': 'legacy',
            'date': '2025-01-01',
            'type': 'speaking',
            'prompt': 'Travel',
            'durationSeconds': 50,
            'band': 9,
            'scorePercent': 100,
          },
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      final progress = ProgressService(prefs);
      await progress.load();
      expect(progress.scoredSessions, isEmpty);
      await progress.saveSpeakingResult(result);
      final restored = ProgressService(prefs);
      await restored.load();
      expect(restored.sessions, hasLength(2));
      expect(restored.sessions.first.band, 9);
      expect(restored.scoredSessions.single.band, 6.5);
      expect(restored.averageBand, 6.5);
      expect(restored.bestBand, 6.5);
    });

    test('analyze throws on empty transcript', () {
      expect(
        () => service.analyze(
          topicTitle: 'T',
          targetSeconds: 60,
          spokenSeconds: 10,
          transcript: '   ',
        ),
        throwsA(isA<EmptyTranscriptException>()),
      );
    });

    test(
      'failed, missing and incomplete responses never generate a score',
      () async {
        for (final backend in [
          null,
          const _ScoringFixture(unavailable: true),
          const _ScoringFixture(invalid: true),
        ]) {
          final analyzer = AiSpeakingAnalysisService(() async => backend);
          await expectLater(
            analyzer.analyze(
              topicTitle: 'Travel',
              targetSeconds: 120,
              spokenSeconds: 40,
              transcript: 'Travelling helps me learn.',
            ),
            throwsA(isA<AiAnalysisException>()),
          );
        }
      },
    );
  });

  group('format helpers', () {
    test('formatDuration renders MM:SS', () {
      expect(formatDuration(90), '01:30');
      expect(formatDuration(300), '05:00');
      expect(formatDuration(0), '00:00');
    });

    test('formatBand and formatPercent handle zero as dash', () {
      expect(formatBand(0), '–');
      expect(formatBand(6.5), '6.5');
      expect(formatPercent(0), '–');
      expect(formatPercent(78.4), '78%');
    });
  });
}
