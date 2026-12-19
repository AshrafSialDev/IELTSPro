import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/services/ai_analysis_service.dart';
import 'package:ielts_pro/services/ai_chat_service.dart';
import 'package:ielts_pro/services/chat_backend.dart';
import 'package:ielts_pro/services/groq_backend_service.dart';

void main() {
  group('AiSpeakingAnalysisService.bandToPercent', () {
    test('maps the 0–9 band range onto 0–100', () {
      expect(AiSpeakingAnalysisService.bandToPercent(9.0), 100);
      expect(AiSpeakingAnalysisService.bandToPercent(0.0), 0);
      expect(AiSpeakingAnalysisService.bandToPercent(4.5), 50);
      // 6.5 / 9 * 100 = 72.2… -> 72
      expect(AiSpeakingAnalysisService.bandToPercent(6.5), 72);
    });

    test('clamps out-of-range input', () {
      expect(AiSpeakingAnalysisService.bandToPercent(-2.0), 0);
      expect(AiSpeakingAnalysisService.bandToPercent(12.0), 100);
    });
  });

  group('AiSpeakingAnalysisService.parseBand', () {
    test('accepts valid bands and snaps to 0.5 steps', () {
      expect(AiSpeakingAnalysisService.parseBand(6.5), 6.5);
      expect(AiSpeakingAnalysisService.parseBand(7), 7.0);
      expect(AiSpeakingAnalysisService.parseBand(6.7), 6.5);
      expect(AiSpeakingAnalysisService.parseBand(6.8), 7.0);
      expect(AiSpeakingAnalysisService.parseBand(0), 0.0);
    });

    test('rejects garbage with AiAnalysisException', () {
      expect(
        () => AiSpeakingAnalysisService.parseBand('6.5'),
        throwsA(isA<AiAnalysisException>()),
      );
      expect(
        () => AiSpeakingAnalysisService.parseBand(null),
        throwsA(isA<AiAnalysisException>()),
      );
      expect(
        () => AiSpeakingAnalysisService.parseBand(-1),
        throwsA(isA<AiAnalysisException>()),
      );
      expect(
        () => AiSpeakingAnalysisService.parseBand(9.5),
        throwsA(isA<AiAnalysisException>()),
      );
      expect(
        () => AiSpeakingAnalysisService.parseBand(double.nan),
        throwsA(isA<AiAnalysisException>()),
      );
    });
  });

  group('AiSpeakingAnalysisService.overallBand', () {
    test('averages categories and snaps to 0.5', () {
      expect(AiSpeakingAnalysisService.overallBand([6.5, 6.0, 5.5, 6.0]), 6.0);
      // mean 6.625 -> 6.5
      expect(AiSpeakingAnalysisService.overallBand([7.0, 6.5, 6.5, 6.5]), 6.5);
    });
  });

  group('AiSpeakingAnalysisService.buildPrompt', () {
    test('contains the rubric, topic, transcript and JSON shape', () {
      final prompt = AiSpeakingAnalysisService.buildPrompt(
        topicTitle: 'Travel',
        targetSeconds: 120,
        spokenSeconds: 90,
        transcript: 'I love to travel because it broadens my mind.',
      );
      expect(prompt, contains('Travel'));
      expect(prompt, contains('I love to travel'));
      expect(prompt, contains('fluency'));
      expect(prompt, contains('lexical'));
      expect(prompt, contains('grammar'));
      expect(prompt, isNot(contains('"delivery"')));
      expect(prompt, contains('Never claim to have heard audio'));
      expect(prompt, contains('JSON ONLY'));
    });

    test('clips very long transcripts to control cost', () {
      final long = 'word ' * 1000; // 5000 chars
      final prompt = AiSpeakingAnalysisService.buildPrompt(
        topicTitle: 'T',
        targetSeconds: 60,
        spokenSeconds: 60,
        transcript: long,
      );
      expect(prompt.contains(long), isFalse);
      expect(prompt, contains('…'));
    });
  });

  group('AiChatService.userTranscript', () {
    test('joins only the user turns, skipping empties', () {
      final history = [
        const ChatMessage(role: 'assistant', content: 'Hello!'),
        const ChatMessage(role: 'user', content: 'I like reading.'),
        const ChatMessage(role: 'assistant', content: 'Why?'),
        const ChatMessage(role: 'user', content: '   '),
        const ChatMessage(role: 'user', content: 'It relaxes me.'),
      ];
      expect(
        AiChatService.userTranscript(history),
        'I like reading.\nIt relaxes me.',
      );
    });

    test('empty history gives an empty transcript', () {
      expect(AiChatService.userTranscript([]), isEmpty);
    });
  });

  group('GroqBackendClient.cleanBaseUrl', () {
    test('trims whitespace and trailing slashes', () {
      expect(
        GroqBackendClient.cleanBaseUrl('  https://x.onrender.com///  '),
        'https://x.onrender.com',
      );
      expect(
        GroqBackendClient.cleanBaseUrl('https://x.onrender.com'),
        'https://x.onrender.com',
      );
    });
  });

  group('GroqBackendClient.looksValid', () {
    test('accepts http(s) URLs with a host', () {
      expect(GroqBackendClient.looksValid('https://x.onrender.com'), isTrue);
      expect(GroqBackendClient.looksValid('http://10.0.2.2:3000/'), isTrue);
    });

    test('rejects empty, partial and non-http URLs', () {
      expect(GroqBackendClient.looksValid(''), isFalse);
      expect(GroqBackendClient.looksValid('not a url'), isFalse);
      expect(GroqBackendClient.looksValid('ftp://x.com'), isFalse);
      expect(GroqBackendClient.looksValid('https://'), isFalse);
    });
  });

  group('ChatBackendException', () {
    test('message is UI-safe and toString returns it', () {
      const e = ChatBackendException('Busy, try later.');
      expect(e.toString(), 'Busy, try later.');
    });
  });

  group('ChatMessage', () {
    test('toApi maps to the backend message shape', () {
      const m = ChatMessage(role: 'user', content: 'Hi');
      expect(m.toApi(), {'role': 'user', 'content': 'Hi'});
    });
  });
}
