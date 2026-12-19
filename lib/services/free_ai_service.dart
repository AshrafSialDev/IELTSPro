import 'dart:async';

import 'package:http/http.dart' as http;

/// UI-safe error from any AI backend. Never contains keys or raw payloads.
class ChatBackendException implements Exception {
  final String message;
  const ChatBackendException(
      [this.message = 'The AI service is unavailable. Please try again.']);

  @override
  String toString() => message;
}

/// Common interface for the AI backends: OpenAI (user's own key) and the
/// built-in free service (no key needed).
abstract class ChatBackend {
  /// Short label for logs/debug only — never shown as a credential.
  String get displayLabel;

  /// One chat-completion request. When [jsonMode] is true the model is asked
  /// to answer with a single JSON object.
  ///
  /// Throws [ChatBackendException] with a UI-safe message on any failure.
  Future<String> chat({
    required List<Map<String, String>> messages,
    bool jsonMode = false,
    double temperature = 0.7,
    int maxTokens = 600,
  });
}

/// Free, keyless AI backend (pollinations.ai). This is what makes the AI
/// features work out of the box with zero setup: no key is baked into the
/// app, so there is nothing to steal from the APK or the git repo.
///
/// Trade-off vs OpenAI: it is a shared free service — slower at busy times
/// and less consistent at strict JSON. Every answer is validated before use,
/// and failures surface as friendly errors, never crashes.
class FreeAiClient implements ChatBackend {
  @override
  String get displayLabel => 'Free AI';

  static const _baseUrl = 'https://text.pollinations.ai';

  /// Flattens the message list into the single prompt the free API takes.
  /// Static + public so tests can assert on it without network access.
  ///
  /// The prompt travels as a GET URL parameter, so the conversation part is
  /// capped: very long voice chats would otherwise exceed URL length limits
  /// and every follow-up would fail. The system instructions are never cut.
  static String buildPrompt(List<Map<String, String>> messages,
      {required bool jsonMode}) {
    final system = messages
        .where((m) => m['role'] == 'system')
        .map((m) => m['content'] ?? '')
        .where((s) => s.isNotEmpty)
        .join('\n');
    var convo = messages
        .where((m) => m['role'] != 'system')
        .map((m) => '${m['role']}: ${m['content'] ?? ''}')
        .join('\n\n');
    if (convo.length > 5000) {
      convo =
          '…[earlier conversation trimmed]…\n\n${convo.substring(convo.length - 5000)}';
    }
    var prompt = system.isEmpty ? convo : '$system\n\n$convo';
    if (jsonMode) {
      prompt += '\n\nIMPORTANT: Reply with JSON ONLY — no other text, '
          'no markdown fences.';
    }
    return prompt;
  }

  @override
  Future<String> chat({
    required List<Map<String, String>> messages,
    bool jsonMode = false,
    double temperature = 0.7,
    int maxTokens = 600,
  }) async {
    final prompt = buildPrompt(messages, jsonMode: jsonMode);
    final url =
        Uri.parse('$_baseUrl/${Uri.encodeComponent(prompt)}?model=openai');

    http.Response res;
    try {
      res = await http.get(url).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const ChatBackendException(
          'The free AI service took too long to answer. Try again.');
    } on Exception {
      throw const ChatBackendException(
          'Could not reach the free AI service. Check your internet connection.');
    }

    if (res.statusCode == 429) {
      throw const ChatBackendException(
          'The free AI service is busy right now. Try again in a minute.');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ChatBackendException(
          'The free AI service returned an error (${res.statusCode}).');
    }
    final text = res.body.trim();
    if (text.isEmpty) {
      throw const ChatBackendException(
          'The free AI service returned an empty response.');
    }
    return text;
  }
}
