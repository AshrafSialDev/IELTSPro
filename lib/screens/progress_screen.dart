import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/service_locator.dart';
import '../models/practice_session.dart';
import '../widgets/stat_card.dart';

/// Progress: totals, averages, bests, and recent sessions.
class ProgressScreen extends StatelessWidget {
  /// Called from the empty state when used inside the tab shell.
  final VoidCallback? onStartPracticing;

  const ProgressScreen({super.key, this.onStartPracticing});

  @override
  Widget build(BuildContext context) {
    final progress = Services.progress;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My Progress')),
      body: progress.isEmpty
          ? _EmptyState(onStartPracticing: onStartPracticing)
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.35,
                  children: [
                    StatCard(
                      label: 'Q&A attempts',
                      value: '${progress.totalQaAttempts}',
                      icon: Icons.forum_outlined,
                    ),
                    StatCard(
                      label: 'Speaking sessions',
                      value: '${progress.totalSpeakingSessions}',
                      icon: Icons.mic_outlined,
                    ),
                    StatCard(
                      label: 'Average score',
                      value: formatPercent(progress.averagePercent),
                      icon: Icons.percent_outlined,
                    ),
                    StatCard(
                      label: 'Average band',
                      value: formatBand(progress.averageBand),
                      icon: Icons.star_outline_rounded,
                    ),
                    StatCard(
                      label: 'Best score',
                      value: formatPercent(
                          progress.bestPercent.toDouble()),
                      icon: Icons.emoji_events_outlined,
                    ),
                    StatCard(
                      label: 'Best band',
                      value: formatBand(progress.bestBand),
                      icon: Icons.military_tech_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _BandChart(),
                const SizedBox(height: 24),
                Text(
                  'Recent sessions',
                  style: text.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ...progress.recentSessions
                    .map((s) => _SessionTile(session: s)),
              ],
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback? onStartPracticing;

  const _EmptyState({this.onStartPracticing});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bar_chart_outlined,
                size: 72, color: scheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              'No practice yet',
              style:
                  text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Complete a Q&A answer or a speaking challenge and your stats will appear here.',
              style: text.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onStartPracticing ??
                  () => Navigator.pop(context),
              child: const Text('Start practicing'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Band score trend across recent speaking sessions.
class _BandChart extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final points = Services.progress.recentSessions
        .where((s) => s.type == PracticeType.speaking && s.band != null)
        .toList()
        .reversed
        .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 12),
              child: Text(
                'Band score over time',
                style: text.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (points.length < 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                child: Text(
                  'Complete at least 2 speaking sessions and your band trend will appear here.',
                  style: text.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: 9,
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: 2,
                          getTitlesWidget: (v, _) => Text(
                            v.toInt().toString(),
                            style: text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                      bottomTitles: const AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: false),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < points.length; i++)
                            FlSpot(i.toDouble(), points[i].band!),
                        ],
                        isCurved: true,
                        color: scheme.primary,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            colors: [
                              scheme.primary.withValues(alpha: 0.30),
                              scheme.primary.withValues(alpha: 0.05),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  final PracticeSession session;

  const _SessionTile({required this.session});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isSpeaking = session.type == PracticeType.speaking;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            isSpeaking ? Icons.mic_outlined : Icons.forum_outlined,
            color: scheme.onPrimaryContainer,
          ),
        ),
        title: Text(
          session.prompt,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '${formatDate(session.date)} • ${formatDuration(session.durationSeconds)}',
            style:
                text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        trailing: isSpeaking && session.scorePercent != null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${session.scorePercent}%',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                  Text(
                    'Band ${formatBand(session.band ?? 0)}',
                    style: text.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}
