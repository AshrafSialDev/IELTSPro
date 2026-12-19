import 'package:flutter/material.dart';

import 'pastel.dart';

/// A small labeled statistic in a pastel box, used on the Progress and
/// result screens.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? background;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PastelCard(
      background: background ?? Pastel.forIcon(icon),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF1A6B4A), size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            style: text.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1A1A1A),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: text.bodySmall?.copyWith(
              color: const Color(0xFF5A5A5A),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
