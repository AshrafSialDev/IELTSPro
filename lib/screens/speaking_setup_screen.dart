import 'package:flutter/material.dart';

import '../core/constants.dart';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Speaking practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Cue card', style: theme.textTheme.titleLarge),
                    TextButton.icon(
                      onPressed: _newTopic,
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('New topic'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SpeakingCueCard(topic: _topic),
                const SizedBox(height: 24),
                Text('Speaking time', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    for (final seconds in AppConstants.speakingDurations)
                      ChoiceChip(
                        selected: seconds == _selectedSeconds,
                        label: Text('${seconds ~/ 60} min'),
                        onSelected: (_) =>
                            setState(() => _selectedSeconds = seconds),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'You have ${AppConstants.prepSeconds} seconds to prepare before recording starts. Review your transcript before sending it for AI feedback.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _continue,
                  icon: const Icon(Icons.mic_none_rounded),
                  label: const Text('Start preparation'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
