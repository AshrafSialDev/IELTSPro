import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Thrown when a recording operation fails.
class RecordingException implements Exception {
  final String message;
  const RecordingException([
    this.message = 'Recording failed. Please try again.',
  ]);

  @override
  String toString() => message;
}

/// Records the user's voice answers to local audio files.
///
/// Only this service touches the `record` plugin and the microphone
/// permission — screens call these methods and handle the documented
/// exceptions with friendly messages.
class SpeechService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentPath;

  /// Path of the recording currently in progress (null when idle).
  String? get currentPath => _currentPath;

  Future<PermissionStatus> permissionStatus() => Permission.microphone.status;

  /// Returns true when the microphone may be used, requesting permission
  /// first if needed. Returns false when denied or permanently blocked —
  /// the UI then explains and offers the app settings.
  Future<bool> ensurePermission() async {
    var status = await Permission.microphone.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied || status.isRestricted) return false;
    status = await Permission.microphone.request();
    return status.isGranted;
  }

  /// Starts a new recording, returning the file path. Throws
  /// [RecordingException] on failure.
  Future<String> startRecording() async {
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/ieltspro_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      _currentPath = path;
      return path;
    } catch (e) {
      throw RecordingException('Could not start recording: $e');
    }
  }

  /// Stops the recording and returns the file path (null if there was
  /// nothing to stop). Throws [RecordingException] on failure.
  Future<String?> stopRecording() async {
    try {
      final path = await _recorder.stop();
      _currentPath = null;
      // Opportunistic cleanup: the temp dir is never reliably cleaned by
      // the OS, so prune old answers here instead of letting them pile up
      // in storage forever.
      unawaited(pruneOldRecordings());
      return path;
    } catch (e) {
      throw RecordingException('Could not stop the recording: $e');
    }
  }

  /// Deletes all but the [keep] newest IELTSPro recordings.
  /// Best-effort: failures are swallowed, never surfaced to the UI.
  Future<void> pruneOldRecordings({int keep = 10}) async {
    try {
      final dir = await getTemporaryDirectory();
      final files = <File>[];
      await for (final entry in dir.list()) {
        if (entry is File &&
            entry.path.contains('ieltspro_') &&
            entry.path.endsWith('.m4a')) {
          files.add(entry);
        }
      }
      if (files.length <= keep) return;
      files.sort(
        (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
      );
      for (final file in files.skip(keep)) {
        try {
          await file.delete();
        } catch (_) {
          // ignore: one bad file must not block the rest
        }
      }
    } catch (_) {
      // ignore: cleanup is best-effort
    }
  }

  /// Stops any in-progress recording and deletes its file. Safe to call
  /// when idle — it simply does nothing.
  Future<void> discardRecording() async {
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {
      // ignore: best-effort cleanup
    }
    final path = _currentPath;
    _currentPath = null;
    if (path != null) await deleteFile(path);
  }

  Future<void> deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // ignore: best-effort cleanup
    }
  }

  /// Live microphone levels from the native recorder, normalized from dBFS.
  Stream<double> get recordingLevels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((amplitude) => amplitude.current)
      .where((db) => db.isFinite)
      .map((db) => ((db + 60) / 60).clamp(0, 1).toDouble());

  Future<bool> get isRecording => _recorder.isRecording();

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}
