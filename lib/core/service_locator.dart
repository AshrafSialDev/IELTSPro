import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_config.dart';
import '../services/ai_analysis_service.dart';
import '../services/ai_chat_service.dart';
import '../services/analysis_service.dart';
import '../services/audio_service.dart';

import '../services/groq_backend_service.dart';
import '../services/notification_service.dart';
import '../services/progress_service.dart';
import '../services/question_service.dart';
import '../services/saved_questions_service.dart';
import '../services/settings_service.dart';
import '../services/speech_service.dart';
import '../services/stt_service.dart';

/// Minimal service locator: every screen reaches app-wide services through
/// [Services], e.g. `Services.audio.speak(text)`.
///
/// Screens never import plugin packages directly — only services do — so a
/// future AI API or a different speech provider plugs in by writing one new
/// service class and wiring it here.
class Services {
  Services._();

  static late final AudioService audio;
  static late final SpeechService speech;
  static late final SttService stt;
  static late final QuestionService questions;
  static late final SpeakingAnalysisService analysis;
  static late final AiChatService aiChat;
  static late final ProgressService progress;
  static late final SettingsService settings;
  static late final NotificationService notifications;
  static late final SavedQuestionsService saved;

  static GroqBackendClient get backend => GroqBackendClient(
    baseUrl: kDebugMode && settings.devUrl.isNotEmpty
        ? settings.devUrl
        : AppConfig.backendUrl,
  );

  static bool _ready = false;
  static bool get isReady => _ready;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    settings = SettingsService(prefs);
    await settings.load();

    progress = ProgressService(prefs);
    await progress.load();

    saved = SavedQuestionsService(prefs);
    await saved.load();

    notifications = NotificationService(settings);
    try {
      await notifications.init();
      // Re-register the daily reminder on every launch (covers reboots).
      await notifications.scheduleDaily();
    } catch (_) {
      // Reminders are best-effort: a notification failure must never stop
      // the app from launching.
    }

    audio = AudioService();
    await audio.init(rate: settings.speechRate, pitch: settings.speechPitch);

    speech = SpeechService();
    stt = SystemSttService();
    questions = QuestionService();

    aiChat = AiChatService(() async => backend);
    analysis = AiSpeakingAnalysisService(() async => backend);

    _ready = true;
  }
}
