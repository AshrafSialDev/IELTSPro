import 'package:flutter/material.dart';

/// A large, easy-to-read MM:SS timer used for recording and countdowns.
class TimerDisplay extends StatelessWidget {
  final int seconds;
  final String? label;
  final bool urgent;

  const TimerDisplay({
    super.key,
    required this.seconds,
    this.label,
    this.urgent = false,
  });

  String get _formatted {
    final clamped = seconds < 0 ? 0 : seconds;
    final m = (clamped ~/ 60).toString().padLeft(2, '0');
    final s = (clamped % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = urgent ? scheme.error : scheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          _formatted,
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
