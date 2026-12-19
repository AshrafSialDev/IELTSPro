import 'package:flutter/material.dart';

/// Shared pastel palette with automatic dark-mode adaptation and subtle
/// surface borders for a crisp, modern educational UI.
class Pastel {
  static const mint = Color(0xFFE9F7EF);
  static const sky = Color(0xFFE3F4FD);
  static const peach = Color(0xFFFFEDDE);
  static const lavender = Color(0xFFEFE7FB);
  static const rose = Color(0xFFFDE8EC);
  static const lemon = Color(0xFFFFF6DB);
  static const neutral = Color(0xFFF1F4F2);

  /// Picks a pastel tint for a feature icon, keeping colors consistent
  /// across screens.
  static Color forIcon(IconData icon) {
    if (icon == Icons.forum_outlined) return mint;
    if (icon == Icons.mic_outlined) return sky;
    if (icon == Icons.bolt_rounded) return peach;
    if (icon == Icons.smart_toy_outlined) return lavender;
    if (icon == Icons.percent_outlined) return lemon;
    if (icon == Icons.star_outline_rounded) return rose;
    if (icon == Icons.emoji_events_outlined) return peach;
    if (icon == Icons.military_tech_outlined) return lavender;
    if (icon == Icons.timer_outlined) return sky;
    if (icon == Icons.text_fields_rounded) return mint;
    return neutral;
  }

  /// Resolves a light pastel tint into a high-contrast surface color for both
  /// light and dark themes.
  static Color resolve(BuildContext context, Color lightTint) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!isDark) return lightTint;
    return Color.alphaBlend(
      lightTint.withValues(alpha: 0.14),
      Theme.of(context).colorScheme.surfaceContainerLow,
    );
  }
}

/// A rounded container with a theme-adaptive pastel tint, subtle border,
/// and smooth ink ripple feedback when tappable.
class PastelCard extends StatelessWidget {
  final Color background;
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  const PastelCard({
    super.key,
    required this.background,
    required this.child,
    this.margin = EdgeInsets.zero,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedBg = Pastel.resolve(context, background);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);

    final content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 1),
      ),
      padding: padding,
      child: child,
    );

    final card = Material(
      color: resolvedBg,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: content,
      ),
    );

    if (margin == EdgeInsets.zero) return card;
    return Padding(padding: margin, child: card);
  }
}