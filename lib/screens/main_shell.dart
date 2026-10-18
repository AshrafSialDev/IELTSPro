import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';

/// App shell: bottom tabs for Home, Progress and Settings.
///
/// Feature screens (Q&A, Speaking Challenge, Rapid Fire) are still pushed
/// on top via named routes, so the tab bar stays for the main sections.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    // Built fresh on every tab switch so stats are never stale.
    final pages = [
      HomeScreen(onOpenProgress: () => _select(1)),
      ProgressScreen(onStartPracticing: () => _select(0)),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Progress',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
