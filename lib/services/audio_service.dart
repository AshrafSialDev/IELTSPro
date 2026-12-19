import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Thrown when question audio cannot be played.
class AudioPlaybackException implements Exception {
  final String message;
  const AudioPlaybackException([
    this.message = 'Audio playback failed. Please try again.',
  ]);

  @override
  String toString() => message;
}

/// All app audio in one place:
/// - text-to-speech for reading questions aloud (flutter_tts)
/// - playback of the user's recorded answers (audioplayers)
///
/// Screens use this service; they never touch the plugins directly.
class AudioService {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  /// True while the TTS engine is speaking a question.
  final ValueNotifier<bool> isSpeaking = ValueNotifier(false);

  // flutter_tts owns one platform callback channel for the whole process.
  // Reuse it for Listening as well as speaking prompts and chat.
  final ValueNotifier<double?> speechProgress = ValueNotifier(null);
  bool speechFailed = false;

  /// True while a recorded answer is playing back.
  final ValueNotifier<bool> isPlayingRecording = ValueNotifier(false);

  Future<void> init({required double rate, required double pitch}) async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(pitch);
      _tts.setProgressHandler((text, start, end, word) {
        if (isSpeaking.value && text.isNotEmpty) {
          speechProgress.value = (end / text.length).clamp(0.0, 1.0);
        }
      });
      _tts.setCompletionHandler(() {
        speechProgress.value = 1;
        isSpeaking.value = false;
      });
      _tts.setCancelHandler(() => isSpeaking.value = false);
      _tts.setErrorHandler((_) {
        speechFailed = true;
        isSpeaking.value = false;
      });
    } catch (_) {
      // TTS unavailable on this device: speak() will report the failure
      // and the UI shows a friendly message.
    }
    _player.onPlayerStateChanged.listen((state) {
      isPlayingRecording.value = state == PlayerState.playing;
    });
    _player.onPlayerComplete.listen((_) {
      isPlayingRecording.value = false;
    });
  }

  // ---------- text to speech ----------

  /// Reads [text] aloud, stopping anything currently spoken.
  Future<void> speak(String text) async {
    await stopSpeaking();
    speechFailed = false;
    speechProgress.value = null;
    isSpeaking.value = true;
    try {
      final result = await _tts.speak(text);
      // flutter_tts returns 1 on success on most platforms.
      if (result != 1) {
        isSpeaking.value = false;
        throw const AudioPlaybackException(
          'Could not play the question audio on this device.',
        );
      }
    } catch (e) {
      isSpeaking.value = false;
      if (e is AudioPlaybackException) rethrow;
      throw const AudioPlaybackException(
        'Could not play the question audio on this device.',
      );
    }
  }

  Future<void> pauseSpeaking() async {
    try {
      await _tts.pause();
    } catch (_) {
      // Pause is best-effort; stop as a fallback.
      await stopSpeaking();
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {
      // ignore: stopping is best-effort
    }
    isSpeaking.value = false;
  }

  Future<void> setRate(double rate) async {
    try {
      await _tts.setSpeechRate(rate);
    } catch (_) {}
  }

  Future<void> setPitch(double pitch) async {
    try {
      await _tts.setPitch(pitch);
    } catch (_) {}
  }

  // ---------- recording playback ----------

  /// Plays back a recorded answer file.
  Future<void> playRecording(String path) async {
    try {
      await _player.stop();
      await _player.play(DeviceFileSource(path));
    } catch (_) {
      isPlayingRecording.value = false;
      throw const AudioPlaybackException(
        'Could not play the recording. The file may be missing.',
      );
    }
  }

  Future<void> pauseRecording() => _player.pause();

  Future<void> resumeRecording() => _player.resume();

  Future<void> stopPlayback() => _player.stop();

  Stream<PlayerState> get playbackState => _player.onPlayerStateChanged;
  Stream<Duration> get playbackPosition => _player.onPositionChanged;
  Stream<Duration?> get playbackDuration => _player.onDurationChanged;

  Future<void> dispose() async {
    speechProgress.dispose();
    isSpeaking.dispose();
    isPlayingRecording.dispose();
    await _player.dispose();
  }
}
