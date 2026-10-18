import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../widgets/feature_card.dart';

/// Home: app title, the two feature cards, and a compact progress summary.
class HomeScreen extends StatefulWidget {
  /// Called when the user taps "View My Progress" (switches to the
  /// Progress tab in the shell).
  final VoidCallback? onOpenProgress;

  const HomeScreen({super.key, this.onOpenProgress});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  void _go(String route) {
    // Refresh the stats when coming back from any screen.
    Navigator.pushNamed(context, route).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                _HeaderCard(),
                const SizedBox(height: 20),
                FeatureCard(
                  icon: Icons.forum_outlined,
                  title: 'Q&A Practice',
                  subtitle:
                      'Listen to an IELTS-style question and answer it.',
                  iconBackground: AppTheme.brandGreenLight,
                  onTap: () => _go('/qa'),
                ),
                const SizedBox(height: 12),
                FeatureCard(
                  icon: Icons.mic_outlined,
                  title: 'Speaking Challenge',
                  subtitle:
                      'Choose a topic, speak, and get your estimated score.',
                  iconBackground: const Color(0xFF0E8A6D),
                  onTap: () => _go('/speaking'),
                ),
                const SizedBox(height: 12),
                FeatureCard(
                  icon: Icons.bolt_rounded,
                  title: 'Rapid Fire',
                  subtitle:
                      '60 seconds — answer as many questions as you can.',
                  iconBackground: const Color(0xFFE03131),
                  onTap: () => _go('/rapidfire'),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onOpenProgress,
                    icon: const Icon(Icons.bar_chart_outlined),
                    label: const Text('View My Progress'),
                  ),
                ),
              ],
            ),
          ),
          // Developer credit pinned to the very bottom of the page.
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: _DeveloperFooter(),
          ),
        ],
      ),
    );
  }
}

/// Stylish credit footer at the bottom of the home screen.
class _DeveloperFooter extends StatelessWidget {
  const _DeveloperFooter();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: scheme.outlineVariant)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.code_rounded,
                size: 14,
                color: scheme.primary,
              ),
            ),
            Expanded(child: Divider(color: scheme.outlineVariant)),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'DEVELOPED BY',
          style: TextStyle(
            fontSize: 8,
            letterSpacing: 3,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Muhammad Ashraf',
          style: GoogleFonts.playfairDisplay(
            fontSize: 10,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w700,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '\u00a9 2026 Sial.Tech \u00b7 All rights reserved',
          style: TextStyle(
            fontSize: 8,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Colorful brand header: green gradient with the app name and tagline.
class _HeaderCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [
            AppTheme.brandGreenLight,
            AppTheme.brandGreenDark,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandGreenLight.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  style: text.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppConstants.tagline,
                  style: text.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.record_voice_over_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
        ],
      ),
    );
  }
}
