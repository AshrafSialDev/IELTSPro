import 'package:flutter/material.dart';

import '../core/service_locator.dart';
import '../models/practice_session.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.showProgress, this.showSettings});
  final VoidCallback? showProgress;
  final VoidCallback? showSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _phraseIndex = 0;

  static const List<Map<String, String>> _dailyPhrases = [
    {
      'phrase': 'Broaden my horizons',
      'meaning':
          'To expand your range of interests, knowledge, and experiences.',
      'example': 'Travelling abroad has really helped broaden my horizons.',
    },
    {
      'phrase': 'A double-edged sword',
      'meaning': 'Something that has both positive and negative consequences.',
      'example':
          'Social media is a double-edged sword for modern communication.',
    },
    {
      'phrase': 'Strike a healthy balance',
      'meaning':
          'To give equal or proper attention to two competing priorities.',
      'example':
          'Remote work makes it easier to strike a healthy work-life balance.',
    },
    {
      'phrase': 'In the foreseeable future',
      'meaning': 'As far ahead as can be reasonably predicted or planned.',
      'example':
          'I plan to continue living in my hometown in the foreseeable future.',
    },
  ];

  void _go(String route) {
    Navigator.pushNamed(context, route).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _listen(String phrase) async {
    if (!Services.isReady) return;
    try {
      await Services.audio.speak(phrase);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Phrase audio is unavailable on this device.'),
          ),
        );
      }
    }
  }

  static const _skills = [
    (
      'Speaking',
      'Cue card & voice',
      Icons.mic_none_rounded,
      Color(0xff2563eb),
      '/speaking',
    ),
    (
      'Writing',
      'Essay practice',
      Icons.edit_note_rounded,
      Color(0xff7c3aed),
      '/writing',
    ),
    (
      'Reading',
      'Passage & quiz',
      Icons.menu_book_rounded,
      Color(0xff0f766e),
      '/reading',
    ),
    (
      'Listening',
      'Audio practice',
      Icons.headphones_rounded,
      Color(0xffb45309),
      '/listening',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final prefs = Services.isReady ? Services.settings : null;
    final progress = Services.isReady ? Services.progress : null;
    final name = prefs?.displayName.trim() ?? '';
    final goal = prefs?.dailyGoal ?? 1;
    final target = prefs?.targetBand;
    final scores = progress?.scoredSessions ?? const <PracticeSession>[];
    final history = [
      for (final s in progress?.sessions ?? const <PracticeSession>[])
        (
          module: s.type == PracticeType.qa ? 'qa' : 'speaking',
          date: s.date,
          description: s.hasVerifiedScore
              ? 'Est. band ${s.band!.toStringAsFixed(1)} · ${s.prompt}'
              : s.prompt,
        ),
      ...?prefs?.activities,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final today = history.where((e) => DateUtils.isSameDay(now, e.date)).length;
    final draft = prefs?.unfinishedModule;
    final next = draft ?? (history.isEmpty ? 'speaking' : history.first.module);
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    final phrase = _dailyPhrases[_phraseIndex];
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final settings = widget.showSettings ?? () => _go('/settings');
    String label(String key) => switch (key) {
      'qa' => 'Q&A Bank',
      'mock' => 'Mock Test',
      _ => key.isEmpty ? 'Practice' : key[0].toUpperCase() + key.substring(1),
    };

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Icon(
                  Icons.school_rounded,
                  size: 22,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ),
        ),
        titleSpacing: 10,
        title: Text.rich(
          TextSpan(
            text: 'IELTS',
            children: [
              TextSpan(
                text: 'Pro',
                style: TextStyle(color: colors.primary),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Your profile',
              onPressed: settings,
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: colors.primaryContainer,
                child: name.isEmpty
                    ? Icon(
                        Icons.person_outline_rounded,
                        color: colors.onPrimaryContainer,
                        size: 20,
                      )
                    : Text(
                        name.characters.first.toUpperCase(),
                        style: type.titleSmall?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              children: [
                Text(
                  name.isEmpty ? '$greeting!' : '$greeting, $name',
                  style: type.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  history.isEmpty
                      ? 'Choose a skill to start your first session.'
                      : '${history.length} sessions · ${scores.isEmpty ? "No speaking estimate yet" : "Speaking average ${progress!.averageBand.toStringAsFixed(1)}"}',
                  style: type.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                _GoalCard(
                  today: today,
                  goal: goal,
                  target: target,
                  onSettings: settings,
                  action: history.isEmpty && draft == null
                      ? 'Start speaking'
                      : 'Continue ${label(next)}',
                  onContinue: () => _go('/$next'),
                ),
                const SizedBox(height: 24),
                Text(
                  'Practice by skill',
                  style: type.titleLarge?.copyWith(fontSize: 19),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, box) {
                    final scaled = MediaQuery.textScalerOf(context).scale(16);
                    final columns = box.maxWidth >= 700 && scaled <= 19
                        ? 4
                        : box.maxWidth < 270 || scaled > 22
                        ? 1
                        : 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final (title, detail, icon, color, route)
                            in _skills)
                          SizedBox(
                            width:
                                (box.maxWidth - 12 * (columns - 1)) / columns,
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _go(route),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          _SkillIcon(icon, color),
                                          const Spacer(),
                                          Icon(
                                            Icons.arrow_outward_rounded,
                                            color: colors.onSurfaceVariant,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Text(title, style: type.titleMedium),
                                      const SizedBox(height: 2),
                                      Text(
                                        detail,
                                        style: type.bodySmall?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (title, subtitle, icon, route) in [
                        (
                          'AI Tutor',
                          'Ask about any IELTS skill',
                          Icons.auto_awesome_rounded,
                          '/tutor',
                        ),
                        (
                          'Mock Test',
                          'Timed mini mock',
                          Icons.timer_outlined,
                          '/mock',
                        ),
                      ]) ...[
                        if (route == '/mock') const Divider(indent: 68),
                        ListTile(
                          leading: _SkillIcon(icon, const Color(0xff2563eb)),
                          title: Text(title, style: type.titleMedium),
                          subtitle: Text(subtitle),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _go(route),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text('Speaking drills', style: type.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (title, icon, path) in [
                      ('AI Examiner', Icons.forum_outlined, '/aichat'),
                      ('Cue Card Test', Icons.layers_outlined, '/speaking'),
                      ('Q&A Bank', Icons.bookmarks_outlined, '/qa'),
                      ('Rapid Fire', Icons.bolt_rounded, '/rapidfire'),
                    ])
                      ActionChip(
                        avatar: Icon(icon, size: 18),
                        label: Text(title),
                        onPressed: () => _go(path),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Phrase of the day',
                                style: type.labelLarge?.copyWith(
                                  color: colors.secondary,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Play phrase',
                              onPressed: () => _listen(phrase['phrase']!),
                              icon: const Icon(Icons.volume_up_outlined),
                            ),
                            IconButton(
                              tooltip: 'Next phrase',
                              onPressed: () => setState(
                                () => _phraseIndex =
                                    (_phraseIndex + 1) % _dailyPhrases.length,
                              ),
                              icon: const Icon(Icons.skip_next_rounded),
                            ),
                          ],
                        ),
                        Text(phrase['phrase']!, style: type.titleMedium),
                        const SizedBox(height: 6),
                        Text(phrase['meaning']!),
                        const SizedBox(height: 8),
                        Text(
                          '“${phrase['example']}”',
                          style: type.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Recent activity', style: type.titleMedium),
                    if (widget.showProgress != null)
                      TextButton(
                        onPressed: widget.showProgress,
                        child: const Text('View progress'),
                      ),
                  ],
                ),
                if (history.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Your completed practice will appear here.',
                      style: type.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final entry in history.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.history_rounded,
                      color: colors.secondary,
                    ),
                    title: Text(label(entry.module)),
                    subtitle: Text(
                      entry.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text(
                      MaterialLocalizations.of(context)
                          .formatShortMonthDay(entry.date),
                      style: type.bodySmall,
                    ),
                  ),
                const SizedBox(height: 28),
                Text(
                  '© Sial.Tech  •  All rights reserved',
                  textAlign: TextAlign.center,
                  style: type.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkillIcon extends StatelessWidget {
  const _SkillIcon(this.icon, this.color);
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.26 : 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Icon(
          icon,
          color: dark ? Color.lerp(color, Colors.white, .55) : color,
          size: 23,
        ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.today,
    required this.goal,
    required this.target,
    required this.action,
    required this.onContinue,
    required this.onSettings,
  });
  final int today, goal;
  final double? target;
  final String action;
  final VoidCallback onContinue, onSettings;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    const mint = Color(0xff5eead4);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xff12254a),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily goal',
                        style: type.titleMedium?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$today of $goal ${goal == 1 ? "session" : "sessions"}',
                        style: type.bodyMedium?.copyWith(
                          color: const Color(0xffd6e6ff),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: mint,
                        ),
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        onPressed: onSettings,
                        label: Text(
                          target == null
                              ? 'Set target band'
                              : 'Target band ${target!.toStringAsFixed(1)}',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  label: 'Daily goal',
                  value: '$today of $goal',
                  child: SizedBox.square(
                    dimension: 76,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CircularProgressIndicator(
                            value: (today / goal).clamp(0, 1),
                            strokeCap: StrokeCap.round,
                            strokeWidth: 7,
                            color: mint,
                            backgroundColor: const Color(0xff314769),
                          ),
                        ),
                        Icon(
                          today >= goal
                              ? Icons.check_rounded
                              : Icons.track_changes_rounded,
                          size: 32,
                          color: mint,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onContinue,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xff2563eb),
                  foregroundColor: Colors.white,
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(action),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
