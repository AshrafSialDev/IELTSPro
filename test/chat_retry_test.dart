import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ielts_pro/core/service_locator.dart';
import 'package:ielts_pro/core/theme.dart';
import 'package:ielts_pro/screens/ai_chat_screen.dart';
import 'package:ielts_pro/services/ai_chat_service.dart';
import 'package:ielts_pro/services/groq_backend_service.dart';

void main() {
  testWidgets('retry submits the original question once and preserves the chat', (tester) async {
    final attempts=<List<dynamic>>[];
    final client=MockClient((request)async{
      attempts.add(jsonDecode(request.body)['messages'] as List);
      if(attempts.length==1){
        return http.Response('{"code":"provider_unavailable"}',503);
      }
      return http.Response('{"reply":"Test reply"}',200);
    });
    Services.aiChat=AiChatService(()async=>GroqBackendClient(baseUrl:'https://ielts.example',client:client));
    tester.view.physicalSize=const Size(320,640);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme:AppTheme.dark, home:const AiChatScreen(tutor:true)));
    await tester.enterText(find.byType(TextField),'Explain paraphrasing');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text(GroqBackendClient.provider),findsOneWidget);
    expect(find.text('Explain paraphrasing'),findsOneWidget);
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(attempts,hasLength(2));
    expect(attempts.last,equals(attempts.first));
    expect(attempts.last.where((m)=>m['role']=='user'),hasLength(1));
    expect(find.text('Test reply'),findsOneWidget);
    expect(find.text('Explain paraphrasing'),findsOneWidget);
    expect(find.text('Retry'),findsNothing);
  });
}
