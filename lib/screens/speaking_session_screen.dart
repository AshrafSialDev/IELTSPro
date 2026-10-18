import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/constants.dart';
import '../core/format.dart';
import '../core/service_locator.dart';
import '../models/speaking_topic.dart';
import '../services/analysis_service.dart';
import '../widgets/timer_display.dart';
import 'speaking_result_screen.dart';

enum _SessionPhase { prep, speaking, analyzing }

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

class _SpeakingSessionScreenState extends State<SpeakingSessionScreen> {
  _SessionPhase _phase = _SessionPhase.prep;
  int _prepLeft = AppConstants.prepSeconds;
  late int _speakLeft;
  Timer? _timer;
  String _transcript = '';
  StreamSubscription<String>? _transcriptSub;
  bool _finishing = false;

  /// Sample text analyzed only when speech recognition is unavailable.
  /// The result screen labels this clearly — never presented as the
  /// user's real speech.
  static const _demoTranscript =
      'I would like to talk about a memorable trip I took last year with my '
      'family. We went to the northern areas, and the mountains were absolutely '
      'beautiful. We stayed there for five days, and every morning we woke up '
      'to an amazing view. We did a lot of hiking, we tried the local food, '
      'and we took hundreds of photos. What made it special was the time we '
      'spent together without any distractions. I remember it so clearly '
      'because it was relaxing and full of laughter, and I would love to go '
      'back again one day.';

  @override
  void initState() {
    super.initState();
    _speakLeft = widget.targetSeconds;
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
    _transcriptSub?.cancel();
    // If the user leaves mid-recording, stop the recorder and throw the
    // partial file away so no mic keeps running in the background.
    if (_phase == _SessionPhase.speaking && !_finishing) {
      Services.stt.cancel();
      Services.speech.stopRecording().then((path) {
        if (path != null) Services.speech.deleteFile(path);
      }).catchError((_) {});
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ---------- preparation ----------

  Future<void> _checkPermissionThenPrepare() async {
    final granted = await Services.speech.ensurePermission();
    if (!mounted) return;
    if (!granted) {
      _showPermissionDialog();
      return;
    }
    _startPrepTimer();
  }

  void _startPrepTimer() {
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
    setState(() => _phase = _SessionPhase.speaking);

    try {
      await Services.speech.startRecording();
    } catch (e) {
      if (mounted) {
        _snack('Recording failed: $e');
        Navigator.pop(context);
      }
      return;
    }

    // Speech recognition is best-effort: the recording still works without it.
    try {
      await Services.stt.startListening();
    } catch (_) {
      if (mounted) {
        _snack('Speech recognition is unavailable — '
            'your audio is still being recorded.');
      }
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_speakLeft <= 1) {
        _finishSpeaking();
      } else {
        setState(() => _speakLeft--);
      }
    });
  }

  Future<void> _finishSpeaking() async {
    if (_finishing) return;
    _finishing = true;
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _phase = _SessionPhase.analyzing);

    String transcript = '';
    try {
      transcript = await Services.stt.stopListening();
    } catch (_) {
      // transcript stays empty -> handled below
    }
    try {
      await Services.speech.stopRecording();
    } catch (e) {
      if (mounted) _snack('Could not save the recording: $e');
    }

    if (!mounted) return;
    if (transcript.trim().isEmpty) {
      _showEmptyTranscriptDialog();
      return;
    }
    await _analyzeAndShow(transcript, notice: null);
  }

  void _showEmptyTranscriptDialog() {
    setState(() => _finishing = false);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('No speech detected'),
        content: const Text(
          'We could not hear any speech — the microphone may be muted or '
          'speech recognition is unavailable on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context); // discard
            },
            child: const Text('Discard'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _analyzeAndShow(
                _demoTranscript,
                notice: 'Demo transcript — speech recognition was unavailable '
                    'on this device, so this sample text was analyzed instead.',
              );
            },
            child: const Text('Use demo text'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _resetToPrep();
            },
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  void _resetToPrep() {
    setState(() {
      _phase = _SessionPhase.prep;
      _prepLeft = AppConstants.prepSeconds;
      _speakLeft = widget.targetSeconds;
      _transcript = '';
      _finishing = false;
    });
    _startPrepTimer();
  }

  Future<void> _analyzeAndShow(String transcript, {String? notice}) async {
    if (!mounted) return;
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
      await Services.progress.saveSpeakingResult(result);
      if (!mounted) return;
      // The result becomes its own page directly above Home: back goes
      // straight back to a static Home, never to the setup/session pages.
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => SpeakingResultScreen(
            result: result,
            notice: notice,
            tryAnotherRoute: widget.resultTryAnotherRoute,
            tryAnotherLabel: widget.resultTryAnotherLabel,
          ),
        ),
        (route) => route.isFirst,
      );
    } on EmptyTranscriptException catch (e) {
      if (mounted) {
        _snack(e.toString());
        _showEmptyTranscriptDialog();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _finishing = false);
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Analysis failed'),
          content: Text(
              'Something went wrong while analyzing your response: $e'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: const Text('Discard'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _resetToPrep();
              },
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.imageAsset != null
            ? 'Picture Description'
            : 'Speaking Challenge'),
        automaticallyImplyLeading: _phase != _SessionPhase.analyzing,
      ),
      body: switch (_phase) {
        _SessionPhase.prep => _PrepView(
            topic: widget.topic,
            imageAsset: widget.imageAsset,
            prepLeft: _prepLeft,
            onSkip: _beginSpeaking,
          ),
        _SessionPhase.speaking => _SpeakingView(
            imageAsset: widget.imageAsset,
            speakLeft: _speakLeft,
            transcript: _transcript,
            onFinish: _finishSpeaking,
          ),
        _SessionPhase.analyzing => const _AnalyzingView(),
      },
    );
  }
}

class _PrepView extends StatelessWidget {
  final SpeakingTopic topic;
  final String? imageAsset;
  final int prepLeft;
  final VoidCallback onSkip;

  const _PrepView({
    required this.topic,
    required this.imageAsset,
    required this.prepLeft,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        if (imageAsset != null) ...[
          _PictureImage(assetPath: imageAsset!),
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(
                  label: Text(topic.category),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(height: 8),
                Text(topic.title,
                    style: text.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        TimerDisplay(seconds: prepLeft, label: 'PREPARATION'),
        const SizedBox(height: 12),
        Text(
          'Use this time to plan your points. The recording starts automatically.',
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Center(
          child: OutlinedButton(
            onPressed: onSkip,
            child: const Text('Skip — start now'),
          ),
        ),
      ],
    );
  }
}

class _SpeakingView extends StatelessWidget {
  final String? imageAsset;
  final int speakLeft;
  final String transcript;
  final VoidCallback onFinish;

  const _SpeakingView({
    required this.imageAsset,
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
        TimerDisplay(
          seconds: speakLeft,
          label: 'SPEAKING — ${formatDuration(speakLeft)} LEFT',
          urgent: speakLeft <= 10,
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _PulseDot(),
            const SizedBox(width: 8),
            Text('Recording… speak now',
                style: text.bodyLarge
                    ?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Live transcript',
                    style: text.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(
                  transcript.isEmpty
                      ? 'Listening… your words will appear here.'
                      : transcript,
                  style: text.bodyMedium?.copyWith(
                    color: transcript.isEmpty
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                    fontStyle: transcript.isEmpty
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: OutlinedButton.icon(
            onPressed: onFinish,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Finish early'),
          ),
        ),
      ],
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
          Text('Analyzing your response…',
              style: text.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(
            'This takes a few seconds.',
            style:
                text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
