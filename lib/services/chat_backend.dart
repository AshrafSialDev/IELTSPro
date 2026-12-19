/// UI-safe error from any AI backend. The message is always safe to show
/// directly in the UI — it never contains keys or raw payloads.
class ChatBackendException implements Exception {
  final String message;
  const ChatBackendException(
      [this.message = 'The AI service is unavailable. Please try again.']);

  @override
  String toString() => message;
}

/// Common interface for AI backends. Screens and services depend only on this,
/// so the backend implementation can change without touching them.
abstract class ChatBackend {
  /// Short label for debugging. Never a credential.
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
