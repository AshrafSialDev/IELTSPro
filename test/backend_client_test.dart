import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ielts_pro/services/groq_backend_service.dart';
import 'package:ielts_pro/services/chat_backend.dart';

void main() {
  const base = 'https://study.example.org';
  const messages = [
    {'role': 'user', 'content': 'Hello'},
  ];
  test(
    'chat sends the expected contract, handles Unicode and refuses redirects',
    () async {
      final api = GroqBackendClient(
        baseUrl: '$base/',
        client: MockClient((request) async {
          expect(request.url.toString(), '$base/api/chat');
          expect(request.followRedirects, isFalse);
          expect(jsonDecode(request.body)['messages'], messages);
          expect(request.headers.containsKey('Authorization'), isFalse);
          return http.Response.bytes(
            utf8.encode(jsonEncode({'reply': 'Résumé'})),
            200,
          );
        }),
      );
      expect(await api.chat(messages: messages), 'Résumé');
    },
  );
  test('rejects unsafe server URLs', () {
    for (final url in [
      'http://example.org',
      'https://user:pass@host',
      'https://host?token=x',
      'https://host#x',
    ]) {
      expect(GroqBackendClient.looksValid(url), isFalse);
    }
  });
  for (final (bool online, Object error, String expected) in [
    (false, http.ClientException('failed'), GroqBackendClient.offline),
    (true, TimeoutException('timeout'), GroqBackendClient.unstable),
    (true, http.ClientException('refused'), GroqBackendClient.server),
    (
      true,
      http.Response('{"code":"provider_unavailable"}', 503),
      GroqBackendClient.provider,
    ),
    (true, http.Response('{"code":"quota"}', 429), GroqBackendClient.provider),
    (true, http.Response('<html>', 502), GroqBackendClient.server),
    (true, http.Response('{"reply":""}', 200), GroqBackendClient.provider),
  ]) {
    test(
      'classify ${error is http.Response ? error.statusCode : error.runtimeType} / $expected',
      () async {
        final api = GroqBackendClient(
          baseUrl: base,
          online: () async => online,
          client: MockClient((_) async {
            if (error is http.Response) return error;
            throw error;
          }),
        );
        await expectLater(
          api.chat(messages: messages),
          throwsA(
            isA<ChatBackendException>().having(
              (e) => e.message,
              'message',
              expected,
            ),
          ),
        );
      },
    );
  }
  test('health requires a configured provider', () async {
    final api = GroqBackendClient(
      baseUrl: base,
      client: MockClient((request) async {
        expect(request.url.path, '/api/health');
        return http.Response('{"ok":true,"geminiConfigured":true}', 200);
      }),
    );
    await api.health();
  });
}
