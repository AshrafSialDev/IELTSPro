import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/service_locator.dart';
import '../models/speaking_topic.dart';
import 'speaking_session_screen.dart';

/// Step 1 of the speaking challenge: pick a duration and a cue card.
class SpeakingSetupScreen extends StatefulWidget {
  const SpeakingSetupScreen({super.key});

  @override
  State<SpeakingSetupScreen> createState() => _SpeakingSetupScreenState();
}

class _SpeakingSetupScreenState extends State<SpeakingSetupScreen> {
  int _selectedSeconds = 120;
  late SpeakingTopic _topic;

  @override
  void initState() {
    super.initState();
    _topic = Services.questions.randomTopic();
  }

  void _newTopic() {
    setState(() {
      _topic = Services.questions.randomTopic(exclude: _topic);
    });
  }

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SpeakingSessionScreen(
          topic: _topic,
          targetSeconds: _selectedSeconds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Speaking Challenge')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            'How long do you want to speak?',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [60, 120, 300].map((seconds) {
              final selected = seconds == _selectedSeconds;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _DurationCard(
                    seconds: seconds,
                    selected: selected,
                    onTap: () =>
                        setState(() => _selectedSeconds = seconds),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your topic',
                style:
                    text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                onPressed: _newTopic,
                icon: const Icon(Icons.shuffle_rounded, size: 18),
                label: const Text('New topic'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Chip(
                    label: Text(_topic.category),
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _topic.title,
                    style: text.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  ..._topic.points.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('•  ',
                              style: text.bodyLarge?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700)),
                          Expanded(
                              child: Text(p, style: text.bodyLarge)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _continue,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
                'Start (${formatDuration(_selectedSeconds)} talk)'),
          ),
          const SizedBox(height: 8),
          Text(
            'You get 30 seconds to prepare, then the timer starts.',
            style:
                text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _DurationCard extends StatelessWidget {
  final int seconds;
  final bool selected;
  final VoidCallback onTap;

  const _DurationCard({
    required this.seconds,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final minutes = seconds ~/ 60;

    return Card(
      color: selected ? scheme.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Text(
                '$minutes',
                style: text.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
              Text(
                minutes == 1 ? 'minute' : 'minutes',
                style: text.bodyMedium?.copyWith(
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
