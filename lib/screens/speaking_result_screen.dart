import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../models/speaking_result.dart';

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
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Speaking feedback')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                if (notice != null) _NoticeBanner(message: notice!),
                _ShareScoreButton(result: result),
                const SizedBox(height: 16),
                if (result.transcript.length > 1500)
                  const _NoticeBanner(
                    message: 'Only the first 1,500 characters of this transcript were assessed.',
                  ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Skills breakdown', style: text.titleMedium),
                        const SizedBox(height: 16),
                        for (final c in result.categories)
                          _CategoryBar(name: c.name, percent: c.percent),
                        const Divider(height: 24),
                        Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            Text(
                              'Time  ${formatDuration(result.spokenSeconds)}',
                              style: text.labelLarge,
                            ),
                            Text(
                              'Words  ${result.wordCount}',
                              style: text.labelLarge,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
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
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: result.suggestions
                        .map(
                          (s) => ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.lightbulb_outline_rounded,
                              color: scheme.primary,
                            ),
                            title: Text(s, style: text.bodyMedium),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => _tryAnother(context),
                  child: Text(tryAnotherLabel),
                ),
                const SizedBox(height: 12),

                OutlinedButton(
                  onPressed: () => _backHome(context),
                  child: const Text('Back to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Button that renders the score card to an image and shares it
/// (e.g. to WhatsApp). The visible summary doubles as the share preview.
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
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not ready');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('render failed');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ieltspro_score.png');
      await file.writeAsBytes(data.buffer.asUint8List());
      final band = widget.result.estimatedBand.toStringAsFixed(1);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text:
              'My IELTSPro transcript practice estimate is $band. '
              'Pronunciation was excluded. This is an unofficial estimate.',
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not share this score. Please retry.'),
          ),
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
        RepaintBoundary(
          key: _cardKey,
          child: _ShareCard(result: widget.result),
        ),
        const SizedBox(height: 10),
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
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xff0f172a),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'IELTSPro   •   ${formatDate(result.date)}',
            style: text.labelMedium?.copyWith(color: const Color(0xff99f6e4)),
          ),
          const SizedBox(height: 16),
          Text(
            'Estimated practice band',
            style: text.titleMedium?.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            children: [
              Text(
                result.estimatedBand.toStringAsFixed(1),
                style: text.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                '${result.overallPercent}% of 9',
                style: text.labelLarge?.copyWith(
                  color: const Color(0xffbfdbfe),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Unofficial AI estimate based on text. Pronunciation excluded.',
            style: text.bodySmall?.copyWith(color: const Color(0xffcbd5e1)),
          ),
        ],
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
                child: Text(
                  name,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                '$percent%',
                style: text.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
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
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Transcript',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(shown, style: text.bodyMedium),
            if (needsToggle) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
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
        Text(
          title,
          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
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
          Icon(Icons.info_outline_rounded, color: scheme.onSecondaryContainer),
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
