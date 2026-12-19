import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/service_locator.dart';
import '../models/practice_session.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.onStartPracticing});

  final VoidCallback? onStartPracticing;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  @override
  Widget build(BuildContext context) {
    final progress = Services.progress;
    final settings = Services.settings;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final activities = settings.activities;
    final sessions = progress.sessions;
    final scored = progress.scoredSessions
      ..sort((a, b) => b.date.compareTo(a.date));
    final target = settings.targetBand;
    final rapidBest = progress.rapidFireBest;
    final empty = sessions.isEmpty && activities.isEmpty && rapidBest == 0;
    final records = [
      for (final session in sessions)
        (
          date: session.date,
          title: session.prompt,
          detail: [
            session.type == PracticeType.qa ? 'Q&A' : 'Speaking',
            formatDuration(session.durationSeconds),
            if (session.hasVerifiedScore)
              'Est. band ${session.band!.toStringAsFixed(1)} · ${session.scorePercent}%',
          ].join(' · '),
          icon: session.type == PracticeType.qa
              ? Icons.forum_outlined
              : Icons.mic_none_rounded,
        ),
      for (final activity in activities)
        (
          date: activity.date,
          title: activity.description,
          detail: switch (activity.module.toLowerCase()) {
            'writing' => 'Writing',
            'reading' => 'Reading',
            'listening' => 'Listening',
            'mock' => 'Mock test',
            _ => activity.module,
          },
          icon: switch (activity.module.toLowerCase()) {
            'writing' => Icons.edit_note_rounded,
            'reading' => Icons.menu_book_rounded,
            'listening' => Icons.headphones_rounded,
            _ => Icons.assignment_outlined,
          },
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: empty
                ? _EmptyState(onStartPracticing: widget.onStartPracticing)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                    itemCount: records.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Practice overview',
                                      style: text.titleMedium,
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 24,
                                      runSpacing: 16,
                                      alignment: WrapAlignment.spaceBetween,
                                      children: [
                                        _Metric(
                                          label: 'Speaking',
                                          value:
                                              '${progress.totalSpeakingSessions}',
                                        ),
                                        _Metric(
                                          label: 'Q&A',
                                          value: '${progress.totalQaAttempts}',
                                        ),
                                        _Metric(
                                          label: 'Other sessions',
                                          value: '${activities.length}',
                                        ),
                                      ],
                                    ),
                                    if (rapidBest > 0) ...[
                                      const Divider(height: 28),
                                      Text(
                                        'Rapid Fire best · $rapidBest in 60 seconds',
                                        style: text.bodyMedium,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _BandChart(scored: scored, target: target),
                            const SizedBox(height: 14),
                            Card(
                              color: scheme.primaryContainer,
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.lightbulb_outline_rounded,
                                          size: 20,
                                          color: scheme.onPrimaryContainer,
                                        ),
                                        Text(
                                          'Next practice',
                                          style: text.titleMedium?.copyWith(
                                            color: scheme.onPrimaryContainer,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _suggestion(scored, target),
                                      style: text.bodyMedium?.copyWith(
                                        color: scheme.onPrimaryContainer,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    FilledButton.tonal(
                                      onPressed: () =>
                                          Navigator.pushNamed(
                                            context,
                                            '/speaking',
                                          ).then((_) {
                                            if (mounted) setState(() {});
                                          }),
                                      child: const Text('Practice speaking'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (records.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  2,
                                  24,
                                  2,
                                  10,
                                ),
                                child: Text(
                                  'Practice history',
                                  style: text.titleMedium,
                                ),
                              ),
                          ],
                        );
                      }
                      final row = records[i - 1];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 19,
                                  backgroundColor: scheme.primaryContainer,
                                  foregroundColor: scheme.onPrimaryContainer,
                                  child: Icon(row.icon, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        row.detail,
                                        style: text.labelMedium?.copyWith(
                                          color: scheme.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(row.title, style: text.bodyMedium),
                                      const SizedBox(height: 6),
                                      Text(
                                        MaterialLocalizations.of(
                                          context,
                                        ).formatMediumDate(row.date.toLocal()),
                                        style: text.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  String _suggestion(List<PracticeSession> scores, double? target) {
    if (scores.isEmpty) {
        return 'Try a timed cue card and submit your transcript for feedback to get your first speaking estimate.';
    }
    final latest = scores.first.band!;
    if (target != null && latest >= target) {
        return 'Your latest speaking estimate reached your target. Try an unfamiliar topic to see whether you can repeat it.';
    }
    if (scores.length > 1 && scores[1].band! > latest) {
      return 'Your last estimate dipped. Repeat your last topic and compare how clearly you explain your main point.';
    }
    if (target != null) {
      return 'Your last speaking estimate was ${latest.toStringAsFixed(1)}. Work toward ${target.toStringAsFixed(1)} by supporting one answer with a specific example.';
    }
    return 'Try the same topic again with a different example, then compare your feedback with the last attempt.';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({this.onStartPracticing});
  final VoidCallback? onStartPracticing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.insights_rounded,
                  size: 32,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Your first session',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Text(
                'Complete a practice activity to start your history. Speaking estimates appear here after you submit a transcript for feedback.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed:
                    onStartPracticing ?? () => Navigator.maybePop(context),
                child: const Text(
                  'Start practicing',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BandChart extends StatelessWidget {
  const _BandChart({required this.scored, required this.target});
  final List<PracticeSession> scored;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final points = scored.take(10).toList().reversed.toList();
    final progress = Services.progress;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Speaking estimates', style: text.titleMedium),
            const SizedBox(height: 10),
            if (points.isNotEmpty) ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 12,
                children: [
                  _Metric(
                    label: 'Latest',
                    value: points.last.band!.toStringAsFixed(1),
                  ),
                  _Metric(
                    label: 'Average',
                    value: progress.averageBand.toStringAsFixed(1),
                  ),
                  _Metric(
                    label: 'Best',
                    value: progress.bestBand.toStringAsFixed(1),
                  ),
                  if (target != null)
                    _Metric(label: 'Target', value: target!.toStringAsFixed(1)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Average score ${progress.averagePercent.round()}% · Best ${progress.bestPercent}%',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const Divider(height: 28),
            ],
            if (points.length < 2)
              Text(
                points.isEmpty
                    ? 'Your trend starts with two scored speaking sessions.'
                    : 'Complete one more scored session to see your trend.',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else ...[
              Text(
                'Last ${points.length} scores · oldest to newest',
                style: text.labelMedium,
              ),
              const SizedBox(height: 16),
              Semantics(
                label:
                    'Speaking band estimates in order: ${points.map((p) => p.band).join(', ')}',
                child: SizedBox(
                  height: 165,
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 9,
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 3,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: scheme.outlineVariant,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 3,
                            reservedSize: 28,
                            getTitlesWidget: (y, _) => Text(
                              '${y.toInt()}',
                              style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var i = 0; i < points.length; i++)
                              FlSpot(i.toDouble(), points[i].band!),
                          ],
                          color: scheme.primary,
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: scheme.primary.withValues(alpha: 0.08),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Unofficial estimates based on your transcript. Pronunciation is excluded.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
