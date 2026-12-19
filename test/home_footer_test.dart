import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/core/theme.dart';
import 'package:ielts_pro/screens/home_screen.dart';
import 'package:ielts_pro/screens/ai_chat_screen.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    double width, {
    bool dark = false,
    Widget child = const HomeScreen(),
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: dark ? AppTheme.dark : AppTheme.light, home: child),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'developer footer follows activity at the bottom of the dashboard',
    (tester) async {
      await pump(tester, 400);
      final copyright = find.textContaining('Sial.Tech');
      await tester.scrollUntilVisible(copyright, 240);
      await tester.pumpAndSettle();
      expect(copyright, findsOneWidget);
      expect(find.textContaining('All rights reserved'), findsOneWidget);
      expect(
        tester.getTopLeft(copyright).dy,
        greaterThan(tester.getBottomLeft(find.text('Recent activity')).dy),
      );
      expect(tester.getBottomLeft(copyright).dy, lessThanOrEqualTo(800));
    },
  );

  testWidgets(
    'home shows a 2x2 skill grid and retains all speaking shortcuts',
    (tester) async {
      await pump(tester, 400);
      for (final label in ['Speaking', 'Writing', 'Reading', 'Listening']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        tester.getTopLeft(find.text('Speaking')).dx,
        tester.getTopLeft(find.text('Reading')).dx,
      );
      expect(
        tester.getTopLeft(find.text('Speaking')).dy,
        tester.getTopLeft(find.text('Writing')).dy,
      );
      await tester.scrollUntilVisible(find.text('Rapid Fire'), 180);
      for (final label in [
        'AI Examiner',
        'Cue Card Test',
        'Q&A Bank',
        'Rapid Fire',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
    },
  );

  testWidgets(
    '320px dark dashboard scrolls without overflow or invented scores',
    (tester) async {
      await pump(tester, 320, dark: true);
      expect(find.text('0 of 1 session'), findsOneWidget);
      expect(find.text('Set target band'), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('Sial.Tech'), 180);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tutor suggestions and voice entry fit on a narrow screen', (
    tester,
  ) async {
    await pump(tester, 320, child: const AiChatScreen(tutor: true));
    expect(find.text('AI Tutor'), findsOneWidget);
    expect(find.byTooltip('Answer by voice'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
