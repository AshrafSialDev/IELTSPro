import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/core/service_locator.dart';
import 'package:ielts_pro/core/theme.dart';
import 'package:ielts_pro/models/practice_session.dart';
import 'package:ielts_pro/screens/progress_screen.dart';
import 'package:ielts_pro/screens/settings_screen.dart';
import 'package:ielts_pro/services/progress_service.dart';
import 'package:ielts_pro/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    Services.progress = ProgressService(prefs);
    Services.settings = SettingsService(prefs);
  });

  setUp(() async {
    await Services.progress.clear();
    await Services.settings.clearActivities();
    await Services.settings.saveProfile('', null, 1);
  });

  void narrow(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('empty progress links back to practice without showing a band', (
    tester,
  ) async {
    narrow(tester);
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProgressScreen(onStartPracticing: () => tapped = true),
      ),
    );
    expect(find.text('Speaking estimates'), findsNothing);
    await tester.tap(find.text('Start practicing'));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow progress keeps old sessions but excludes unverified scores',
    (tester) async {
      narrow(tester);
      final samples = [
        for (var i = 0; i < 3; i++)
          PracticeSession(
            id: 'session$i',
            type: PracticeType.speaking,
            date: DateTime(2025, 1, i + 1),
            prompt: 'Short practice $i',
            durationSeconds: 60,
            isAiScored: i != 2,
            band: i == 2 ? 9 : 6 + i.toDouble(),
            scorePercent: i == 2 ? 100 : 70,
          ),
      ];
      await prefs.setString(
        'ieltspro_sessions_v1',
        jsonEncode(samples.map((e) => e.toJson()).toList()),
      );
      await Services.progress.load();
      await Services.settings.recordActivity('reading', 'Review completed');
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.dark, home: const ProgressScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('6.5'), findsOneWidget);
      expect(find.text('9.0'), findsNothing);
      await tester.scrollUntilVisible(find.text('Short practice 2'), 200);
      expect(find.textContaining('Est. band 9'), findsNothing);
      expect(find.text('Review completed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'study profile editor preserves target and goal after name edit',
    (tester) async {
      narrow(tester);
      await Services.settings.saveProfile('Test learner', 7.5, 2);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.dark, home: const SettingsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('7.5'), findsOneWidget);
      expect(find.text('2 sessions'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit study profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Learner');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final reloaded = SettingsService(prefs);
      expect(reloaded.displayName, 'Learner');
      expect(reloaded.targetBand, 7.5);
      expect(reloaded.dailyGoal, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
