import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../models/speaking_result.dart';
import '../widgets/stat_card.dart';

/// Result of a speaking challenge: percentage, estimated band, category
/// scores, transcript insights, and suggestions.
class SpeakingResultScreen extends StatelessWidget {
  final SpeakingResult result;
  final String? notice;

  /// Named route the "Try Another" button replaces this page with, and
  /// the button's label (speaking topics vs pictures).
  final String tryAnotherRoute;
  final String tryAnotherLabel;

  const SpeakingResultScreen({
    super.key,
    required this.result,
    this.notice,
    this.tryAnotherRoute = '/speaking',
    this.tryAnotherLabel = 'Try Another Topic',
  });

  void _tryAnother(BuildContext context) {
    // Replace the result page with a fresh setup page (still above Home).
    Navigator.pushReplacementNamed(context, tryAnotherRoute);
  }

  void _backHome(BuildContext context) {
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Result'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          if (notice != null) _NoticeBanner(message: notice!),
          if (result.isDemo) const _DemoBanner(),
          const SizedBox(height: 8),
          _ScoreRing(percent: result.overallPercent),
          const SizedBox(height: 16),
          Text(
            'Estimated IELTS Band',
            style: text.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.1,
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            result.estimatedBand.toStringAsFixed(1),
            style: text.displayMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            'Estimated practice score — not an official IELTS score.',
            style:
                text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ...result.categories.map((c) => _CategoryBar(
                name: c.name,
                percent: c.percent,
              )),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Speaking time',
                  value: formatDuration(result.spokenSeconds),
                  icon: Icons.timer_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Words spoken',
                  value: '${result.wordCount}',
                  icon: Icons.text_fields_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _TranscriptCard(transcript: result.transcript),
          if (result.fillerCounts.isNotEmpty) ...[
            const SizedBox(height: 16),
            _ChipSection(
              title: 'Filler words',
              chips: result.fillerCounts.entries
                  .map((e) => '"${e.key}" ×${e.value}')
                  .toList(),
            ),
          ],
          if (result.repeatedWords.isNotEmpty) ...[
            const SizedBox(height: 16),
            _ChipSection(
              title: 'Repeated words',
              chips: result.repeatedWords.entries
                  .map((e) => '"${e.key}" ×${e.value}')
                  .toList(),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Suggestions',
            style:
                text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: result.suggestions
                    .map((s) => ListTile(
                          dense: true,
                          leading: Icon(Icons.lightbulb_outline_rounded,
                              color: scheme.primary),
                          title: Text(s, style: text.bodyMedium),
                        ))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => _tryAnother(context),
            child: Text(tryAnotherLabel),
          ),
          const SizedBox(height: 12),
          _ShareScoreButton(result: result),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _backHome(context),
            child: const Text('Back to Home'),
          ),
        ],
      ),
    );
  }
}

/// Button that renders the score card to an image and shares it
/// (e.g. to WhatsApp). The card itself is laid out offstage.
class _ShareScoreButton extends StatefulWidget {
  final SpeakingResult result;

  const _ShareScoreButton({required this.result});

  @override
  State<_ShareScoreButton> createState() => _ShareScoreButtonState();
}

class _ShareScoreButtonState extends State<_ShareScoreButton> {
  final GlobalKey _cardKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Let the offstage card lay out before capturing it.
      await Future.delayed(const Duration(milliseconds: 50));
      final boundary = _cardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not ready');
      final image = await boundary.toImage(pixelRatio: 3);
      final data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('render failed');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ieltspro_score.png');
      await file.writeAsBytes(data.buffer.asUint8List());
      final band = widget.result.estimatedBand.toStringAsFixed(1);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'I scored Band $band in IELTS speaking practice on '
              'IELTSPro! Practice. Speak. Improve.',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share the score: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _share,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.share_outlined, size: 18),
            label: const Text('Share my score'),
          ),
        ),
        // Rendered offstage only for the screenshot.
        Offstage(
          child: RepaintBoundary(
            key: _cardKey,
            child: _ShareCard(result: widget.result),
          ),
        ),
      ],
    );
  }
}

/// Branded score card, rendered to an image for sharing.
class _ShareCard extends StatelessWidget {
  final SpeakingResult result;

  const _ShareCard({required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 360,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B7A43), Color(0xFF0E8A6D)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'IELTSPro',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'MY SPEAKING SCORE',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 11,
              letterSpacing: 3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            result.estimatedBand.toStringAsFixed(1),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 72,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          Text(
            'Estimated Band  •  ${result.overallPercent}%',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            formatDate(result.date),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Practice. Speak. Improve.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  final int percent;
  const _ScoreRing({required this.percent});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: SizedBox(
        width: 176,
        height: 176,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 176,
              height: 176,
              child: CircularProgressIndicator(
                value: percent / 100,
                strokeWidth: 14,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.surfaceContainerHighest,
                color: scheme.primary,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$percent%',
                    style: text.displaySmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                Text('overall',
                    style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  final String name;
  final int percent;

  const _CategoryBar({required this.name, required this.percent});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(name,
                      style: text.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w500))),
              Text('$percent%',
                  style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TranscriptCard extends StatefulWidget {
  final String transcript;
  const _TranscriptCard({required this.transcript});

  @override
  State<_TranscriptCard> createState() => _TranscriptCardState();
}

class _TranscriptCardState extends State<_TranscriptCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final needsToggle = widget.transcript.length > 220;
    final shown = _expanded || !needsToggle
        ? widget.transcript
        : '${widget.transcript.substring(0, 220)}…';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Transcript',
                style:
                    text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(shown, style: text.bodyMedium),
            if (needsToggle) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded ? 'Show less' : 'Show more',
                  style: text.bodyMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChipSection extends StatelessWidget {
  final String title;
  final List<String> chips;

  const _ChipSection({required this.title, required this.chips});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: chips.map((c) => Chip(label: Text(c))).toList(),
        ),
      ],
    );
  }
}

class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.science_outlined, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Demo analysis — connect an AI service for real scoring.',
              style: text.bodySmall?.copyWith(
                color: scheme.onTertiaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final String message;
  const _NoticeBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded,
              color: scheme.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: text.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
