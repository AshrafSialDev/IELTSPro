import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import 'chat_backend.dart';

/// Talks only to the IELTSPro proxy. Provider credentials stay on the server.
class GroqBackendClient implements ChatBackend {
  GroqBackendClient({required this.baseUrl, this.client, this.online});
  final String baseUrl;
  final http.Client? client;
  final Future<bool?> Function()? online;

  static const offline =
      'No internet connection. Please check your internet connection and try again.';
  static const unstable =
      'Your internet connection is unstable. Please check your connection and retry.';
  static const server =
      'Unable to connect to the IELTSPro server. Please try again.';
  static const provider =
      'AI services are temporarily unavailable. Please try again later.';
  static const setup = 'Set up your AI server in Settings to start practice.';
  static const _network = MethodChannel('ieltspro/connectivity');

  @override
  String get displayLabel => 'AI server';
  static String cleanBaseUrl(String raw) =>
      raw.trim().replaceAll(RegExp(r'/+$'), '');

  static bool looksValid(String raw) {
    final uri = Uri.tryParse(cleanBaseUrl(raw));
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535) {
      return false;
    }
    if (uri.scheme == 'https') return true;
    if (!kDebugMode || uri.scheme != 'http') return false;
    final parts = uri.host.split('.').map(int.tryParse).toList();
    if (uri.host == 'localhost') return true;
    if (parts.length != 4 || parts.any((i) => i == null || i < 0 || i > 255)) {
      return false;
    }
    return uri.host == '127.0.0.1' ||
        parts[0] == 10 ||
        (parts[0] == 192 && parts[1] == 168) ||
        (parts[0] == 172 && parts[1]! >= 16 && parts[1]! <= 31);
  }

  Future<bool?> _isOnline() async {
    try {
      return await (online?.call() ?? _network.invokeMethod<bool>('online'));
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _request(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final base = cleanBaseUrl(baseUrl);
    if (!looksValid(base)) throw const ChatBackendException(setup);
    if (client == null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        base.startsWith('http:')) {
      bool allowed = false;
      try {
        allowed =
            await _network.invokeMethod<bool>(
              'cleartextAllowed',
              Uri.parse(base).host,
            ) ==
            true;
      } on Exception {
        // Fail closed when the platform policy cannot be checked.
      }
      if (!allowed) {
        throw const ChatBackendException(
          'Use HTTPS or configure this host in the Android debug network policy.',
        );
      }
    }
    final request = http.Request(
      body == null ? 'GET' : 'POST',
      Uri.parse('$base/api/$path'),
    )..followRedirects = false;
    if (AppConfig.appSecret.isNotEmpty &&
        base == cleanBaseUrl(AppConfig.backendUrl)) {
      request.headers['x-app-secret'] = AppConfig.appSecret;
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final transport = client ?? http.Client();
    late http.Response res;
    try {
      res = await transport
          .send(request)
          .then(http.Response.fromStream)
          .timeout(Duration(seconds: body == null ? 8 : 55));
    } on TimeoutException {
      throw ChatBackendException(
        await _isOnline() == false ? offline : unstable,
      );
    } on Exception catch (e) {
      if (await _isOnline() == false) throw const ChatBackendException(offline);
      final interrupted = RegExp(
        'reset|timed out|closed before|broken pipe',
        caseSensitive: false,
      ).hasMatch(e.toString());
      throw ChatBackendException(interrupted ? unstable : server);
    } finally {
      if (client == null) transport.close();
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const ChatBackendException(
        'Server access denied. Check the server address and access settings.',
      );
    }
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } on FormatException {
      // A gateway can return HTML instead of the API error envelope.
    }
    if (data?['code'] == 'provider_unavailable' || data?['code'] == 'quota') {
      throw const ChatBackendException(provider);
    }
    if (res.statusCode == 429) {
      throw const ChatBackendException(
        'Too many requests. Wait a minute and retry.',
      );
    }
    if (res.statusCode == 400 || res.statusCode == 413) {
      throw const ChatBackendException(
        'The request was rejected. Shorten your message and retry.',
      );
    }
    if (res.statusCode != 200 || data == null) {
      throw const ChatBackendException(server);
    }
    return data;
  }

  Future<void> health() async {
    final data = await _request('health');
    if (data['ok'] != true) throw const ChatBackendException(server);
    if (data['geminiConfigured'] != true && data['groqConfigured'] != true) {
      throw const ChatBackendException(provider);
    }
  }

  @override
  Future<String> chat({
    required List<Map<String, String>> messages,
    bool jsonMode = false,
    double temperature = 0.7,
    int maxTokens = 600,
  }) async {
    final data = await _request('chat', {
      'messages': messages,
      'jsonMode': jsonMode,
      'temperature': temperature,
      'maxTokens': maxTokens,
    });
    final reply = data['reply'];
    if (reply is! String || reply.trim().isEmpty) {
      throw const ChatBackendException(provider);
    }
    return reply.trim();
  }
}
