import 'dart:async';

import 'package:flutter/material.dart';

import '../core/service_locator.dart';
import '../models/question.dart';
import '../widgets/timer_display.dart';

enum _Phase { intro, playing, done }

/// Rapid Fire: 60 seconds to answer as many Part 1 style questions as
/// possible. Each "Next" tap counts one answered question; the best score
/// is kept in progress storage.
class RapidFireScreen extends StatefulWidget {
  const RapidFireScreen({super.key});

  @override
  State<RapidFireScreen> createState() => _RapidFireScreenState();
}

class _RapidFireScreenState extends State<RapidFireScreen> {
  static const _roundSeconds = 60;

  _Phase _phase = _Phase.intro;
  int _secondsLeft = _roundSeconds;
  int _answered = 0;
  int _best = 0;
  bool _muted = false;
  Question? _question;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _best = Services.progress.rapidFireBest;
  }

  @override
  void dispose() {
    _timer?.cancel();
    Services.audio.stopSpeaking();
    super.dispose();
  }

  void _start() {
    setState(() {
      _phase = _Phase.playing;
      _secondsLeft = _roundSeconds;
      _answered = 0;
    });
    _nextQuestion();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        _finish();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _nextQuestion() {
    final q = Services.questions.randomQuestion(exclude: _question);
    setState(() => _question = q);
    if (!_muted) {
      // Best-effort: the round works fine without audio too.
      Services.audio.speak(q.text).catchError((_) {});
    }
  }

  void _answerNext() {
    if (_phase != _Phase.playing) return;
    setState(() => _answered++);
    Services.audio.stopSpeaking();
    _nextQuestion();
  }

  Future<void> _finish() async {
    if (_phase != _Phase.playing) return;
    _timer?.cancel();
    await Services.audio.stopSpeaking();
    await Services.progress.saveRapidFireScore(_answered);
    if (!mounted) return;
    setState(() {
      _best = Services.progress.rapidFireBest;
      _phase = _Phase.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rapid Fire'),
        actions: [
          if (_phase == _Phase.playing)
            IconButton(
              icon: Icon(
                  _muted ? Icons.volume_off_outlined : Icons.volume_up_outlined),
              tooltip: _muted ? 'Unmute questions' : 'Mute questions',
              onPressed: () {
                setState(() => _muted = !_muted);
                if (_muted) Services.audio.stopSpeaking();
              },
            ),
        ],
      ),
      body: switch (_phase) {
        _Phase.intro => _IntroView(best: _best, onStart: _start),
        _Phase.playing => _PlayingView(
            secondsLeft: _secondsLeft,
            answered: _answered,
            question: _question,
            onNext: _answerNext,
          ),
        _Phase.done => _DoneView(
            answered: _answered,
            best: _best,
            onAgain: _start,
            onHome: () => Navigator.pop(context),
          ),
      },
    );
  }
}

class _IntroView extends StatelessWidget {
  final int best;
  final VoidCallback onStart;

  const _IntroView({required this.best, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE03131),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(Icons.bolt_rounded,
                      color: Colors.white, size: 38),
                ),
                const SizedBox(height: 16),
                Text(
                  'How it works',
                  style: text.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  'You get 60 seconds. A question appears and is read aloud — '
                  'answer it out loud, then tap "Next question". '
                  'Answer as many as you can before the time runs out!',
                  style: text.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            best > 0 ? 'Your best: $best questions' : 'No rounds yet — set your first record!',
            style: text.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start 60-second round'),
        ),
      ],
    );
  }
}

class _PlayingView extends StatelessWidget {
  final int secondsLeft;
  final int answered;
  final Question? question;
  final VoidCallback onNext;

  const _PlayingView({
    required this.secondsLeft,
    required this.answered,
    required this.question,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        TimerDisplay(
          seconds: secondsLeft,
          label: 'RAPID FIRE — ${secondsLeft}s LEFT',
          urgent: secondsLeft <= 10,
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            '$answered answered',
            style: text.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (question != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Chip(
                    label: Text(question!.topic),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    question!.text,
                    style: text.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onNext,
          icon: const Icon(Icons.skip_next_rounded),
          label: const Text('Next question'),
        ),
        const SizedBox(height: 8),
        Text(
          'Answer out loud, then tap next.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _DoneView extends StatelessWidget {
  final int answered;
  final int best;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  const _DoneView({
    required this.answered,
    required this.best,
    required this.onAgain,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isRecord = answered >= best && answered > 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isRecord
                  ? Icons.emoji_events_rounded
                  : Icons.bolt_rounded,
              size: 72,
              color: scheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              '$answered',
              style: text.displayLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
            Text(
              answered == 1 ? 'question answered' : 'questions answered',
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              isRecord
                  ? 'New personal best!'
                  : 'Personal best: $best',
              style: text.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAgain,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Play again'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onHome,
                child: const Text('Back to Home'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
