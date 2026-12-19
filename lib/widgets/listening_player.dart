import 'dart:async';

import 'package:flutter/material.dart';

import '../core/service_locator.dart';
import '../data/practice_exercises.dart';
import '../services/audio_service.dart';

/// Displays the position reported by the speech engine, never a simulated clock.
class ListeningPlayer extends StatefulWidget {
  const ListeningPlayer({
    super.key,
    required this.once,
    required this.played,
    required this.onStart,
  });

  final bool once;
  final bool played;
  final VoidCallback onStart;

  @override
  State<ListeningPlayer> createState() => _ListeningPlayerState();
}

class _ListeningPlayerState extends State<ListeningPlayer> {
  AudioService? _audio;
  bool _busy = false;
  bool _playing = false;
  bool _error = false;
  double? _fraction;

  void _sync() {
    final audio = _audio;
    if (!mounted || audio == null || !_playing) return;
    setState(() {
      _playing = audio.isSpeaking.value;
      _fraction = audio.speechProgress.value;
      _error = audio.speechFailed;
    });
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final audio = Services.audio;
      if (_audio == null) {
        _audio = audio;
        audio.isSpeaking.addListener(_sync);
        audio.speechProgress.addListener(_sync);
      }
      if (_playing) {
        await audio.stopSpeaking();
      } else {
        await audio.speak(listeningText).timeout(const Duration(seconds: 8));
        if (!mounted) {
          await audio.stopSpeaking();
          return;
        }
        _playing = true;
        _sync();
        if (!_error) widget.onStart();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _error = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _audio?.isSpeaking.removeListener(_sync);
    _audio?.speechProgress.removeListener(_sync);
    if (_busy || _playing) unawaited(_audio?.stopSpeaking());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.once && widget.played && !_playing && !_error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: _playing ? _fraction : _fraction ?? 0,
          semanticsLabel: 'Playback progress',
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: locked || _busy ? null : _toggle,
          icon: Icon(_playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text(
            _busy
                ? 'Starting…'
                : _playing
                ? 'Stop audio'
                : locked
                ? 'Playback used'
                : _error
                ? 'Retry audio'
                : 'Play audio',
          ),
        ),
        if (_error)
          const Text('Check that an English voice is installed and retry.'),
        if (widget.once && !locked)
          const Text('One play only. Stopping ends this playback.'),
      ],
    );
  }
}
