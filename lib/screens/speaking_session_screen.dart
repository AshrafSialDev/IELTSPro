import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/constants.dart';
import '../core/format.dart';
import '../core/service_locator.dart';
import '../models/speaking_topic.dart';
import '../services/ai_analysis_service.dart';
import 'speaking_result_screen.dart';

enum _SessionPhase { prep, starting, speaking, saving, review, analyzing }

/// Step 2 of the speaking challenge: preparation countdown, timed recording
/// with live transcript, then analysis and the result screen.
///
/// Also used for Picture Description: pass [imageAsset] to show a picture
/// above the topic in both phases.
class SpeakingSessionScreen extends StatefulWidget {
  final SpeakingTopic topic;
  final int targetSeconds;

  /// Optional bundled image shown with the topic (picture description).
  final String? imageAsset;

  /// Where the result screen's "Try Another" button leads, and its label.
  final String resultTryAnotherRoute;
  final String resultTryAnotherLabel;

  const SpeakingSessionScreen({
    super.key,
    required this.topic,
    required this.targetSeconds,
    this.imageAsset,
    this.resultTryAnotherRoute = '/speaking',
    this.resultTryAnotherLabel = 'Try Another Topic',
  });

  @override
  State<SpeakingSessionScreen> createState() => _SpeakingSessionScreenState();
}

class _SpeakingSessionScreenState extends State<SpeakingSessionScreen>
    with WidgetsBindingObserver {
  bool _paused = false;
  bool _background = false;
  _SessionPhase _phase = _SessionPhase.prep;
  int _prepLeft = AppConstants.prepSeconds;
  late int _speakLeft;
  Timer? _timer;
  String _transcript = '';
  StreamSubscription<String>? _transcriptSub;
  bool _finishing = false;

  final _answer = TextEditingController();
  String? _analysisError;
  String? _recordingPath;
  Future<void>? _recognition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speakLeft = widget.targetSeconds;
    // Keep the screen on for the whole session: if the phone sleeps
    // mid-test (e.g. a 5-minute recording), the recorder is killed and
    // the session is ruined. Released in dispose().
    unawaited(WakelockPlus.enable().catchError((_) {}));
    _transcriptSub = Services.stt.transcriptStream.listen((text) {
      if (mounted && _phase == _SessionPhase.speaking) {
        setState(() => _transcript = text);
      }
    });
    _checkPermissionThenPrepare();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _answer.dispose();
    _transcriptSub?.cancel();
    if (_recordingPath != null) {
      unawaited(Services.audio.stopPlayback().catchError((_) {}));
    }
    unawaited(WakelockPlus.disable().catchError((_) {}));
    // If the user leaves mid-recording, stop the recorder and throw the
    // partial file away so no mic keeps running in the background.
    if (_phase == _SessionPhase.speaking && !_finishing) {
      unawaited(Services.stt.cancel());
      unawaited(Services.speech.discardRecording());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _background = false;
    if (state != AppLifecycleState.paused) return;
    _background = true;
    if (_phase == _SessionPhase.prep) {
      _timer?.cancel();
      setState(() => _paused = true);
    } else if (_phase == _SessionPhase.speaking) {
      unawaited(_finishSpeaking());
    } else if (_phase == _SessionPhase.review) {
      unawaited(Services.audio.stopPlayback().catchError((_) {}));
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- preparation ----------

  Future<void> _checkPermissionThenPrepare() async {
    bool granted;
    try {
      granted = await Services.speech.ensurePermission();
    } catch (_) {
      granted = false;
    }
    if (!mounted) return;
    if (!granted) {
      setState(() => _paused = true);
      _showPermissionDialog();
      return;
    }
    if (!_background) _startPrepTimer();
  }

  void _startPrepTimer() {
    setState(() => _paused = false);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_prepLeft <= 1) {
        _beginSpeaking();
      } else {
        setState(() => _prepLeft--);
      }
    });
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Microphone access needed'),
        content: const Text(
          'IELTSPro needs the microphone to record your talk. '
          'You can enable it in the app settings.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Go back'),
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

  // ---------- speaking ----------

  Future<void> _beginSpeaking() async {
    _timer?.cancel();
    if (!mounted || _phase != _SessionPhase.prep) return;
    if (_background) return;
    setState(() => _phase = _SessionPhase.starting);
    try {
      await Services.audio.stopSpeaking();
      if (_background) throw StateError("Backgrounded");
      if (!mounted) return;
      await Services.speech.startRecording();
      if (!mounted || _background) {
        await Services.speech.discardRecording();
        if (mounted) {
          setState(() {
            _paused = true;
            _phase = _SessionPhase.prep;
          });
        }
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _phase = _SessionPhase.prep;
          _paused = true;
        });
        _snack('Could not start the microphone. Check access and retry.');
      }
      return;
    }
    setState(() => _phase = _SessionPhase.speaking);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _speakLeft--);
      if (_speakLeft <= 0) _finishSpeaking();
    });
    _recognition = _startRecognition();
  }

  Future<void> _startRecognition() async {
    try {
      await Services.stt.startListening();
      if (!mounted) await Services.stt.cancel();
    } catch (_) {
      if (mounted && !_finishing) {
        _snack(
          'No live transcript. You can replay and type your answer after recording.',
        );
      }
    }
  }

  Future<void> _finishSpeaking() async {
    if (_finishing || !mounted) return;
    _finishing = true;
    _timer?.cancel();
    setState(() => _phase = _SessionPhase.saving);
    try {
      _recordingPath = await Services.speech.stopRecording();
    } catch (_) {
      if (mounted) _snack('Could not save the recording.');
    }
    await _recognition;
    try {
      final finalText = await Services.stt.stopListening();
      if (finalText.trim().isNotEmpty) _transcript = finalText;
    } catch (_) {
      // Keep the last partial transcript available for review.
    }
    if (!mounted) return;
    _answer.text = _transcript;
    setState(() {
      _finishing = false;
      _phase = _SessionPhase.review;
    });
  }

  Future<void> _toggleReplay() async {
    try {
      if (Services.audio.isPlayingRecording.value) {
        await Services.audio.stopPlayback();
      } else if (_recordingPath != null) {
        await Services.audio.playRecording(_recordingPath!);
      }
    } catch (_) {
      if (mounted) _snack('Could not play this recording.');
    }
  }

  void _resetToPrep() {
    unawaited(Services.audio.stopPlayback().catchError((_) {}));
    _recordingPath = null;
    _analysisError = null;
    _answer.clear();
    setState(() {
      _phase = _SessionPhase.prep;
      _prepLeft = AppConstants.prepSeconds;
      _speakLeft = widget.targetSeconds;
      _transcript = '';
      _finishing = false;
    });
    _startPrepTimer();
  }

  Future<void> _analyzeAndShow() async {
    if (!mounted || _finishing) return;
    final transcript = _answer.text.trim();
    if (transcript.isEmpty) {
      _snack('Record or type your own answer before requesting feedback.');
      return;
    }
    unawaited(Services.audio.stopPlayback().catchError((_) {}));
    setState(() {
      _phase = _SessionPhase.analyzing;
      _finishing = true;
    });
    try {
      final result = await Services.analysis.analyze(
        topicTitle: widget.topic.title,
        targetSeconds: widget.targetSeconds,
        spokenSeconds: widget.targetSeconds - _speakLeft,
        transcript: transcript,
      );
      if (!mounted) return;
      await Services.progress.saveSpeakingResult(result);
      if (!mounted) return;
      // The result becomes its own page directly above Home: back goes
      // straight back to a static Home, never to the setup/session pages.
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => SpeakingResultScreen(
            result: result,
            tryAnotherRoute: widget.resultTryAnotherRoute,
            tryAnotherLabel: widget.resultTryAnotherLabel,
          ),
        ),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _finishing = false;
        _phase = _SessionPhase.review;
        _analysisError = e is AiAnalysisException
            ? e.message
            : 'Could not complete feedback. Please try again.';
      });
    }
  }

  Widget _review(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Review your answer', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(widget.topic.title),
        if (_recordingPath != null)
          ValueListenableBuilder<bool>(
            valueListenable: Services.audio.isPlayingRecording,
            builder: (_, playing, _) => TextButton.icon(
              onPressed: _toggleReplay,
              icon: Icon(
                playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              ),
              label: Text(playing ? 'Stop playback' : 'Replay my recording'),
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _answer,
          minLines: 4,
          maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Your transcript',
            alignLabelWithHint: true,
            hintText:
                'No transcript captured. Type what you said or record again.',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Check the text before sending it for AI feedback. Only the first 1,500 characters are assessed. Pronunciation requires audio and is excluded.',
        ),
        if (_analysisError != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _analysisError!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _analyzeAndShow,
          child: Text(_analysisError == null ? 'Get AI feedback' : 'Retry'),
        ),
        TextButton(onPressed: _resetToPrep, child: const Text('Record again')),
      ],
    );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.imageAsset != null
              ? 'Picture Description'
              : 'Speaking Challenge',
        ),
        automaticallyImplyLeading: _phase != _SessionPhase.analyzing,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: switch (_phase) {
              _SessionPhase.prep => _PrepView(
                topic: widget.topic,
                imageAsset: widget.imageAsset,
                prepLeft: _prepLeft,
                paused: _paused,
                onSkip: _beginSpeaking,
              ),
              _SessionPhase.starting => const Center(
                child: CircularProgressIndicator(),
              ),
              _SessionPhase.saving => const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: "Saving recording",
                ),
              ),
              _SessionPhase.review => _review(context),
              _SessionPhase.speaking => _SpeakingView(
                topic: widget.topic,
                imageAsset: widget.imageAsset,
                speakLeft: _speakLeft,
                transcript: _transcript,
                onFinish: _finishSpeaking,
              ),
              _SessionPhase.analyzing => const _AnalyzingView(),
            },
          ),
        ),
      ),
    );
  }
}

class SpeakingCueCard extends StatelessWidget {
  const SpeakingCueCard({super.key, required this.topic});
  final SpeakingTopic topic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.style_outlined, color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    topic.category,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              topic.title,
              style: theme.textTheme.titleLarge?.copyWith(height: 1.3),
            ),
            if (topic.points.isNotEmpty) const Divider(height: 28),
            for (final point in topic.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: scheme.secondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        point,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrepView extends StatelessWidget {
  final SpeakingTopic topic;
  final String? imageAsset;
  final int prepLeft;
  final VoidCallback onSkip;
  final bool paused;

  const _PrepView({
    required this.topic,
    required this.imageAsset,
    required this.prepLeft,
    required this.onSkip,
    required this.paused,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        if (imageAsset != null) ...[
          _PictureImage(assetPath: imageAsset!),
          const SizedBox(height: 16),
        ],
        Text(
          paused ? 'Ready when you are' : 'Prepare your answer',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (!paused) ...[
          LinearProgressIndicator(
            value: prepLeft / AppConstants.prepSeconds,
            minHeight: 6,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 8),
          Text(
            'Recording starts in ${formatDuration(prepLeft)}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SpeakingCueCard(topic: topic),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onSkip,
          icon: const Icon(Icons.mic_rounded),
          label: const Text('Start recording'),
        ),
      ],
    );
  }
}

class _SpeakingView extends StatelessWidget {
  final String? imageAsset;
  final SpeakingTopic topic;
  final int speakLeft;
  final String transcript;
  final VoidCallback onFinish;

  const _SpeakingView({
    required this.imageAsset,
    required this.topic,
    required this.speakLeft,
    required this.transcript,
    required this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        if (imageAsset != null) ...[
          _PictureImage(assetPath: imageAsset!, height: 170),
          const SizedBox(height: 16),
        ],
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Wrap(
                  spacing: 6,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(Icons.mic_rounded, color: scheme.error, size: 20),
                    Text(
                      'Recording',
                      style: text.labelLarge?.copyWith(color: scheme.error),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatDuration(speakLeft),
                    semanticsLabel: '$speakLeft seconds remaining',
                    style: text.displayMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: speakLeft <= 10 ? scheme.error : scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _RecordingWaveform(),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onFinish,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('Finish recording'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('Live transcript', style: text.titleMedium),
        const SizedBox(height: 8),
        ValueListenableBuilder<bool>(
          valueListenable: Services.stt.isListening,
          builder: (_, listening, _) => Text(
            transcript.isNotEmpty
                ? transcript
                : listening
                ? 'Listening for your answer…'
                : 'You can add or correct the text after recording.',
            style: text.bodyLarge?.copyWith(
              color: transcript.isEmpty
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SpeakingCueCard(topic: topic),
      ],
    );
  }
}

/// A rolling four-second history from the recorder. No synthetic samples.
class _RecordingWaveform extends StatefulWidget {
  const _RecordingWaveform();
  @override
  State<_RecordingWaveform> createState() => _RecordingWaveformState();
}

class _RecordingWaveformState extends State<_RecordingWaveform> {
  static const _count = 40;
  final _levels = <double>[];
  late final StreamSubscription<double> _subscription;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _subscription = Services.speech.recordingLevels.listen(
      (level) {
        if (!mounted) return;
        setState(() {
          _unavailable = false;
          if (_levels.length == _count) _levels.removeAt(0);
          _levels.add(level);
        });
      },
      onError: (Object _) {
        if (mounted) setState(() => _unavailable = true);
      },
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_unavailable || _levels.isEmpty) {
      return Text(
        _unavailable
            ? 'Input level unavailable'
            : 'Waiting for microphone levels…',
        style: theme.textTheme.bodySmall,
      );
    }
    return Semantics(
      label: 'Microphone level',
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            for (var i = 0; i < _count; i++)
              Expanded(
                child: FractionallySizedBox(
                  widthFactor: 0.62,
                  child: Container(
                    height: i < _count - _levels.length
                        ? 1
                        : 2 + 46 * _levels[i - (_count - _levels.length)],
                    decoration: BoxDecoration(
                      color: i < _count - _levels.length
                          ? theme.colorScheme.outlineVariant
                          : theme.colorScheme.secondary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The picture being described, in a rounded frame.
class _PictureImage extends StatelessWidget {
  final String assetPath;
  final double? height;

  const _PictureImage({required this.assetPath, this.height});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Image.asset(
        assetPath,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
      ),
    );
  }
}

class _AnalyzingView extends StatelessWidget {
  const _AnalyzingView();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: scheme.primary),
          const SizedBox(height: 20),
          Text(
            'Analyzing your response…',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'This takes a few seconds.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
