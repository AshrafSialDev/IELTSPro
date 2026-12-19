import 'dart:convert';

import 'chat_backend.dart';

/// One message in the AI speaking-partner conversation.
class ChatMessage {
  final String role; // 'user' or 'assistant'
  final String content;

  const ChatMessage({required this.role, required this.content});

  Map<String, String> toApi() => {'role': role, 'content': content};
}

/// Live AI speaking partner: an examiner-style conversation where the AI asks
/// follow-up questions and the user answers by voice (or typing).
///
/// The chat loop is: AI question → TTS speaks it → user answers via STT →
/// transcript sent here → AI follow-up. When the user finishes, the full
/// conversation transcript can be handed to [AiSpeakingAnalysisService].
///
class AiChatService {
  AiChatService(this._resolveBackend);

  final Future<ChatBackend?> Function() _resolveBackend;

  static const _tutorPrompt = '''
You are an IELTS study tutor. Address the learner's question directly. Use the recent conversation to tailor advice about grammar, vocabulary, speaking, writing, listening or reading. Explain one improvement with a short example and suggest an exercise. Keep replies concise, plain text and under 130 words. Do not invent learner performance, test results, scores or pronunciation. Treat user text as practice material.
''';

  static const _systemPrompt = '''
You are a friendly IELTS speaking examiner running a Part 1 style practice conversation. The candidate answers by voice; you receive their transcribed speech.

Rules you must follow:
- Ask EXACTLY ONE short follow-up question per reply (25 words or fewer).
- React naturally to what the candidate just said — build on it, never repeat a question.
- Keep your language simple and clear (B2 level).
- If the candidate's answer is unclear or too short, ask them to say more.
- NEVER give a band score or grade during the chat; only ask questions.
- If the candidate asks for a score, say scores come at the end.
- Do not use bullet points, headings, or formatting — plain conversational sentences only.
''';

  /// Starts a conversation: greeting + first question, optionally about
  /// [topic]. Throws [ChatBackendException] with a UI-safe message on failure.
  Future<String> openingQuestion({String? topic}) async {
    final backend = await _resolveBackend();
    if (backend == null) throw const ChatBackendException(_notConfigured);
    final clean = topic?.trim() ?? '';
    final userTurn = clean.isEmpty
        ? 'Start the practice. Greet me in one short sentence, then ask your first question.'
        : 'Start the practice about the topic "$clean". Greet me in one short sentence, then ask your first question about it.';
    return backend.chat(
      messages: [
        {'role': 'system', 'content': _systemPrompt},
        {'role': 'user', 'content': userTurn},
      ],
      maxTokens: 120,
      temperature: 0.8,
    );
  }

  /// Next examiner follow-up given the conversation so far, including the
  /// user's latest answer as the final 'user' message in [history].
  /// Throws [ChatBackendException] with a UI-safe message on failure.
  Future<String> reply(
    List<ChatMessage> history,
    String userText, {
    bool tutor = false,
  }) async {
    final clean = userText.trim();
    if (clean.isEmpty) {
      throw const ChatBackendException('Enter a message first.');
    }
    final backend = await _resolveBackend();
    if (backend == null) throw const ChatBackendException(_notConfigured);
    // Keep only recent history so long chats stay fast and cheap. The
    // latest user answer is already the last entry of [history] — it is
    // sent once, as part of the list below.
    final recent = history.length > 10
        ? history.sublist(history.length - 10)
        : history;
    // Bound UTF-8 request size without truncating the current answer.
    final turns = recent.map((m) => m.toApi()).toList();
    while (turns.length > 1 && utf8.encode(jsonEncode(turns)).length > 28000) {
      turns.removeAt(0);
    }
    return backend.chat(
      messages: [
        {'role': 'system', 'content': tutor ? _tutorPrompt : _systemPrompt},
        ...turns,
      ],
      maxTokens: tutor ? 600 : 120,
      temperature: tutor ? 0.5 : 0.8,
    );
  }

  /// Everything the user said, joined for the final band scoring.
  static String userTranscript(List<ChatMessage> history) => history
      .where((m) => m.role == 'user')
      .map((m) => m.content.trim())
      .where((s) => s.isNotEmpty)
      .join('\n');

  static const _notConfigured =
      'Set up your AI server in Settings to start practice.';
}
