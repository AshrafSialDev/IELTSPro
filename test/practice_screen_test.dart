import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/screens/practice_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> showPractice(WidgetTester tester, String module) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 720);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: PracticeScreen(module: module)));
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Reading marks answers using the passage', (tester) async {
    await showPractice(tester, 'reading');
    await press(tester, 'Start practice');
    await press(tester, 'Sewing machines');
    await press(tester, 'Next question');
    await press(tester, 'True');
    await press(tester, 'Next question');
    await press(tester, 'False');
    await press(tester, 'Submit');
    expect(find.text('Reading · 2 of 3 correct'), findsOneWidget);
    expect(find.text('Correct: Not given'), findsOneWidget);
  });

  testWidgets('A writing draft survives leaving the screen', (tester) async {
    await showPractice(tester, 'writing');
    await press(tester, 'Start practice');
    await tester.enterText(find.byType(TextField), 'A shared workshop');
    await tester.pump();
    expect(find.text('3 words'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await showPractice(tester, 'writing');
    expect(find.text('A shared workshop'), findsOneWidget);
    await press(tester, 'Submit');
    expect(find.text('Writing · 3 words'), findsOneWidget);
    expect(find.text('Request feedback'), findsOneWidget);
  });

  for (final module in ['listening', 'mock']) {
    testWidgets(
      '$module fits at 320px and hides transcript before submission',
      (tester) async {
        await showPractice(tester, module);
        await press(
          tester,
          module == 'mock' ? 'Start mini mock' : 'Start practice',
        );
        expect(find.text('Play audio'), findsOneWidget);
        expect(find.text('Transcript'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
