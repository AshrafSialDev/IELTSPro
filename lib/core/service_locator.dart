import 'package:shared_preferences/shared_preferences.dart';

import '../services/analysis_service.dart';
import '../services/audio_service.dart';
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
  static late final ProgressService progress;
  static late final SettingsService settings;
  static late final NotificationService notifications;
  static late final SavedQuestionsService saved;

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
    await notifications.init();
    // Re-register the daily reminder on every launch (covers reboots).
    await notifications.scheduleDaily();

    audio = AudioService();
    await audio.init(rate: settings.speechRate, pitch: settings.speechPitch);

    speech = SpeechService();
    stt = SystemSttService();
    questions = QuestionService();

    // v1: clearly-labeled demo analyzer. Swap for a real AI implementation
    // here later — no screen changes needed.
    analysis = MockSpeakingAnalysisService();

    _ready = true;
  }
}
