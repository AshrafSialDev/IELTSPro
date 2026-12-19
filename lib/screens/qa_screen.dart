import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/service_locator.dart';
import '../models/question.dart';
import '../widgets/mic_button.dart';
import '../widgets/pastel.dart';
import '../widgets/timer_display.dart';
import 'saved_questions_screen.dart';

enum _QaPhase { showing, recording, review }

/// Q&A Practice: a random IELTS-style question is shown and read aloud;
/// the user answers by voice, then replays, re-records, or saves the answer.
class QaScreen extends StatefulWidget {
  /// When set, practice starts with this question (from saved questions).
  final Question? initialQuestion;

  const QaScreen({super.key, this.initialQuestion});

  @override
  State<QaScreen> createState() => _QaScreenState();
}

class _QaScreenState extends State<QaScreen> {
  Question? _question;
  _QaPhase _phase = _QaPhase.showing;
  int _recordSeconds = 0;
  Timer? _timer;
  String? _recordingPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadQuestion(initial: widget.initialQuestion);
    Services.audio.isSpeaking.addListener(_onAudioState);
    Services.audio.isPlayingRecording.addListener(_onAudioState);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _setWakelock(false);
    Services.audio.isSpeaking.removeListener(_onAudioState);
    Services.audio.isPlayingRecording.removeListener(_onAudioState);
    Services.audio.stopSpeaking();
    Services.audio.stopPlayback();
    super.dispose();
  }

  void _onAudioState() {
    if (mounted) setState(() {});
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Keeps the screen on while recording (a sleeping phone kills the
  /// recorder); always released when recording ends or the screen closes.
  void _setWakelock(bool on) {
    unawaited((on ? WakelockPlus.enable() : WakelockPlus.disable())
        .catchError((_) {}));
  }

  // ---------- question ----------

  void _loadQuestion({Question? initial}) {
    setState(() {
      _question = initial ??
          Services.questions.randomQuestion(exclude: _question);
      _phase = _QaPhase.showing;
      _recordSeconds = 0;
      _recordingPath = null;
    });
  }

  Future<void> _speakQuestion() async {
    final q = _question;
    if (q == null || _busy) return;
    try {
      await Services.audio.speak(q.text);
    } catch (e) {
      if (mounted) _snack(e.toString());
    }
  }

  Future<void> _stopSpeaking() async {
    await Services.audio.stopSpeaking();
  }

  // ---------- recording ----------

  Future<void> _startAnswering() async {
    if (_busy || _phase == _QaPhase.recording) return;
    setState(() => _busy = true);
    try {
      final granted = await Services.speech.ensurePermission();
      if (!granted) {
        if (mounted) _showPermissionDialog();
        return;
      }
      await Services.audio.stopSpeaking();
      await Services.speech.discardRecording();
      final path = await Services.speech.startRecording();
      _recordingPath = path;
      _setWakelock(true);
      _recordSeconds = 0;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
      setState(() => _phase = _QaPhase.recording);
    } catch (e) {
      if (mounted) _snack('Recording failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopRecording() async {
    if (_phase != _QaPhase.recording) return;
    _timer?.cancel();
    _setWakelock(false);
    setState(() => _busy = true);
    try {
      final path = await Services.speech.stopRecording();
      setState(() {
        _recordingPath = path;
        _phase = _QaPhase.review;
      });
    } catch (e) {
      if (mounted) {
        _snack('Could not stop the recording: $e');
        setState(() => _phase = _QaPhase.showing);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- review ----------

  Future<void> _togglePlayback() async {
    final path = _recordingPath;
    if (path == null) return;
    try {
      if (Services.audio.isPlayingRecording.value) {
        await Services.audio.pauseRecording();
      } else {
        await Services.audio.playRecording(path);
      }
    } catch (e) {
      if (mounted) _snack(e.toString());
    }
  }

  Future<void> _deleteRecording() async {
    await Services.speech.discardRecording();
    await Services.audio.stopPlayback();
    _setWakelock(false);
    if (mounted) {
      setState(() {
        _recordingPath = null;
        _recordSeconds = 0;
        _phase = _QaPhase.showing;
      });
      _snack('Recording deleted.');
    }
  }

  Future<void> _recordAgain() async {
    await Services.speech.discardRecording();
    await Services.audio.stopPlayback();
    if (mounted) {
      setState(() {
        _recordingPath = null;
        _recordSeconds = 0;
      });
      _startAnswering();
    }
  }

  Future<void> _continue() async {
    final q = _question;
    if (q == null) return;
    setState(() => _busy = true);
    try {
      await Services.progress.saveQaAttempt(
        question: q,
        durationSeconds: _recordSeconds,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Answer saved to your progress.')),
        );
        _loadQuestion();
      }
    } catch (e) {
      if (mounted) _snack('Could not save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Microphone access needed'),
        content: const Text(
          'IELTSPro needs the microphone to record your answers. '
          'You can enable it in the app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final question = _question;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Q&A Practice'),
        actions: [
          ValueListenableBuilder<Set<String>>(
            valueListenable: Services.saved.savedIds,
            builder: (context, ids, _) {
              final q = _question;
              final saved = q != null && ids.contains(q.id);
              return IconButton(
                icon: Icon(saved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_outline_rounded),
                tooltip: saved ? 'Remove bookmark' : 'Save question',
                onPressed:
                    q == null ? null : () => Services.saved.toggle(q.id),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.format_list_bulleted_rounded),
            tooltip: 'Saved questions',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SavedQuestionsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: question == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                _QuestionCard(
                  question: question,
                  compact: _phase != _QaPhase.showing,
                  onNewQuestion:
                      _phase == _QaPhase.showing && !_busy ? _loadQuestion : null,
                  onSpeak: _speakQuestion,
                  onStopSpeaking: _stopSpeaking,
                ),
                const SizedBox(height: 20),
                switch (_phase) {
                  _QaPhase.showing => _AnswerPrompt(
                      busy: _busy, onStart: _startAnswering),
                  _QaPhase.recording => _RecordingView(
                      seconds: _recordSeconds,
                      onStop: _busy ? null : _stopRecording,
                    ),
                  _QaPhase.review => _ReviewView(
                      seconds: _recordSeconds,
                      busy: _busy,
                      onTogglePlayback: _togglePlayback,
                      onDelete: _deleteRecording,
                      onRecordAgain: _recordAgain,
                      onContinue: _continue,
                    ),
                },
              ],
            ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final Question question;
  final bool compact;
  final VoidCallback? onNewQuestion;
  final VoidCallback onSpeak;
  final VoidCallback onStopSpeaking;

  const _QuestionCard({
    required this.question,
    required this.compact,
    required this.onNewQuestion,
    required this.onSpeak,
    required this.onStopSpeaking,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final speaking = Services.audio.isSpeaking.value;

    return PastelCard(
      background: Pastel.sky,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Chip(
                label: Text(question.topic),
                visualDensity: VisualDensity.compact,
              ),
              const Spacer(),
              if (onNewQuestion != null)
                IconButton(
                  icon: const Icon(Icons.shuffle_rounded),
                  tooltip: 'New question',
                  onPressed: onNewQuestion,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            question.text,
            style: (compact ? text.titleLarge : text.headlineSmall)
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: speaking ? onStopSpeaking : onSpeak,
                icon: Icon(speaking
                    ? Icons.stop_rounded
                    : Icons.volume_up_rounded),
                label: Text(speaking ? 'Stop' : 'Listen'),
              ),
              const SizedBox(width: 8),
              if (!speaking)
                OutlinedButton.icon(
                  onPressed: onSpeak,
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: const Text('Replay'),
                ),
              if (speaking) ...[
                const SizedBox(width: 12),
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: scheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AnswerPrompt extends StatelessWidget {
  final bool busy;
  final VoidCallback onStart;

  const _AnswerPrompt({required this.busy, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          'Read the question, listen to it, then answer out loud.',
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: busy ? null : onStart,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Icon(Icons.mic_rounded),
          label: const Text('Start Answering'),
        ),
      ],
    );
  }
}

class _RecordingView extends StatelessWidget {
  final int seconds;
  final VoidCallback? onStop;

  const _RecordingView({required this.seconds, required this.onStop});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        const SizedBox(height: 8),
        TimerDisplay(seconds: seconds, label: 'RECORDING'),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _PulseDot(),
            const SizedBox(width: 8),
            Text(
              'Recording your answer…',
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 24),
        MicButton(isRecording: true, onTap: onStop ?? () {}),
        const SizedBox(height: 12),
        Text(
          'Tap the button to stop',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.3).animate(_c),
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _ReviewView extends StatelessWidget {
  final int seconds;
  final bool busy;
  final VoidCallback onTogglePlayback;
  final VoidCallback onDelete;
  final VoidCallback onRecordAgain;
  final VoidCallback onContinue;

  const _ReviewView({
    required this.seconds,
    required this.busy,
    required this.onTogglePlayback,
    required this.onDelete,
    required this.onRecordAgain,
    required this.onContinue,
  });

  String _fmt(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final playing = Services.audio.isPlayingRecording.value;

    return Column(
      children: [
        PastelCard(
          background: Pastel.peach,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconButton.filled(
                onPressed: busy ? null : onTogglePlayback,
                icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                tooltip: playing ? 'Pause' : 'Replay answer',
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your answer',
                      style: text.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    'Duration ${_fmt(seconds)}',
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onRecordAgain,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Record Again'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: busy ? null : onContinue,
            child: const Text('Continue'),
          ),
        ),
      ],
    );
  }
}
