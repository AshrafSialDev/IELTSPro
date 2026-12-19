import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Thrown when speech recognition cannot be used on this device.
class SttUnavailableException implements Exception {
  final String message;
  const SttUnavailableException([
    this.message = 'Speech recognition is not available on this device.',
  ]);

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
  bool _available = false;
  int _attempt = 0;

  @override
  Future<bool> get isAvailable async {
    // Permissions and installed recognizers can change while the app is open.
    // Only a successful initialization may be reused.
    if (_available) return true;
    try {
      _available = await _stt.initialize(
        onStatus: (status) {
          _listening.value = status == SpeechToText.listeningStatus;
        },
        onError: (error) {
          _lastError = error.errorMsg;
          _listening.value = false;
        },
      );
      return _available;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> startListening() async {
    final attempt = ++_attempt;
    _latest = '';
    if (!await isAvailable || attempt != _attempt) {
      throw const SttUnavailableException();
    }
    // Reset the recognizer before every attempt. Without this, one failed
    // listen (e.g. a brief offline moment) leaves the native recognizer
    // half-open, and every later listen() is silently ignored until the
    // app restarts — the permanent "No speech detected" bug.
    try {
      await _stt.cancel();
    } catch (_) {
      // ignore: reset is best-effort
    }
    if (attempt != _attempt) throw const SttUnavailableException();
    _lastError = null;
    _listening.value = false;
    try {
      await _stt.listen(
        onResult: (result) {
          if (attempt != _attempt) return;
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
      while (attempt == _attempt &&
          !_stt.isListening &&
          _lastError == null &&
          waitedMs < 3000) {
        await Future.delayed(const Duration(milliseconds: 200));
        waitedMs += 200;
      }
      if (attempt != _attempt) throw const SttUnavailableException();
      if (!_stt.isListening) {
        throw SttUnavailableException(
          _lastError ?? 'Speech recognition did not start on this device.',
        );
      }
      _listening.value = true;
    } catch (e) {
      if (attempt != _attempt) throw const SttUnavailableException();
      _listening.value = false;
      // Leave the recognizer clean so the next attempt can start fresh
      // instead of inheriting this failure's half-open state.
      try {
        await _stt.cancel();
      } catch (_) {
        // ignore: cleanup is best-effort
      }
      if (e is SttUnavailableException) rethrow;
      throw const SttUnavailableException(
        'Could not start speech recognition. Please retry.',
      );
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
    _attempt++;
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
