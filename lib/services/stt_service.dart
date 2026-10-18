import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Thrown when speech recognition cannot be used on this device.
class SttUnavailableException implements Exception {
  final String message;
  const SttUnavailableException(
      [this.message = 'Speech recognition is not available on this device.']);

  @override
  String toString() => message;
}

/// Converts the user's speech into text.
///
/// Abstract on purpose: the v1 implementation uses the device's built-in
/// recognizer via the `speech_to_text` package (free). A different provider
/// later means one new class implementing this interface — screens stay
/// untouched.
abstract class SttService {
  Future<bool> get isAvailable;
  Future<void> startListening();
  Future<String> stopListening();
  Future<void> cancel();
  Stream<String> get transcriptStream;
  ValueNotifier<bool> get isListening;
}

/// System implementation backed by the Android speech recognizer.
class SystemSttService implements SttService {
  final SpeechToText _stt = SpeechToText();
  final StreamController<String> _transcripts =
      StreamController<String>.broadcast();
  final ValueNotifier<bool> _listening = ValueNotifier(false);

  String _latest = '';
  String? _lastError;
  bool? _available;

  SystemSttService() {
    // Keep our listening flag in sync with the recognizer's real status,
    // and remember the last error so we can report WHY it failed.
    _stt.statusListener = (status) {
      _listening.value = status == SpeechToText.listeningStatus;
    };
    _stt.errorListener = (error) {
      _lastError = error.errorMsg;
    };
  }

  @override
  Future<bool> get isAvailable async {
    _available ??= await _initializeSafely();
    return _available!;
  }

  Future<bool> _initializeSafely() async {
    try {
      return await _stt.initialize();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> startListening() async {
    if (!await isAvailable) {
      throw const SttUnavailableException();
    }
    _latest = '';
    _lastError = null;
    try {
      await _stt.listen(
        onResult: (result) {
          _latest = result.recognizedWords;
          _transcripts.add(result.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(minutes: 10),
          pauseFor: const Duration(seconds: 20),
          partialResults: true,
          cancelOnError: true,
        ),
      );
      // NOTE: speech_to_text 7.x listen() returns null (not a bool) even on
      // success. The native side reports the 'listening' status
      // asynchronously, which can take a moment on slow devices — so poll
      // briefly instead of trusting a single immediate check. A fixed
      // short delay caused false "did not start" failures.
      var waitedMs = 0;
      while (!_stt.isListening && _lastError == null && waitedMs < 3000) {
        await Future.delayed(const Duration(milliseconds: 200));
        waitedMs += 200;
      }
      if (!_stt.isListening) {
        throw SttUnavailableException(
          _lastError ?? 'Speech recognition did not start on this device.',
        );
      }
      _listening.value = true;
    } catch (e) {
      _listening.value = false;
      if (e is SttUnavailableException) rethrow;
      throw SttUnavailableException('Could not start speech recognition: $e');
    }
  }

  @override
  Future<String> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {
      // ignore: stopping is best-effort
    }
    _listening.value = false;
    return _latest.trim();
  }

  @override
  Future<void> cancel() async {
    try {
      await _stt.cancel();
    } catch (_) {
      // ignore
    }
    _listening.value = false;
    _latest = '';
  }

  @override
  Stream<String> get transcriptStream => _transcripts.stream;

  @override
  ValueNotifier<bool> get isListening => _listening;
}
