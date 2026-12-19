import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ielts_pro/models/speaking_result.dart';
import 'package:ielts_pro/models/speaking_topic.dart';
import 'package:ielts_pro/screens/speaking_result_screen.dart';
import 'package:ielts_pro/screens/speaking_session_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Narrow speaking cards and feedback in ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Widget app(Widget screen) => MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.2)),
          child: child!,
        ),
        home: screen,
      );
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: SingleChildScrollView(
              child: SpeakingCueCard(
                topic: SpeakingTopic(
                  id: 'one',
                  title: 'Describe an interesting place in your town.',
                  points: [
                    'Where it is',
                    'How you get there',
                    'Why it matters to you',
                  ],
                  category: 'Travel and local places',
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Why it matters to you'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(
          SpeakingResultScreen(
            result: SpeakingResult(
              id: 'one',
              date: DateTime(2025),
              topicTitle: 'A local place',
              targetSeconds: 120,
              spokenSeconds: 60,
              transcript: 'A quiet park. ' * 30,
              overallPercent: 72,
              estimatedBand: 6.5,
              categories: const [
                CategoryScore(name: 'Grammar Range & Accuracy', percent: 72),
              ],
              wordCount: 90,
              fillerCounts: const {},
              repeatedWords: const {},
              suggestions: const ['Try a longer sentence.'],
              isDemo: false,
            ),
          ),
        ),
      );
      expect(find.textContaining('Pronunciation excluded'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Show more').hitTestable(),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show more').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Show less'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
