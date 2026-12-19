import 'package:flutter/foundation.dart';

class AppConfig {
  static const backendUrl = String.fromEnvironment(
    'IELTSPRO_BACKEND_URL',
    defaultValue: kDebugMode
        ? String.fromEnvironment('IELTSPRO_DEV_URL')
        : String.fromEnvironment('IELTSPRO_PROD_URL'),
  );
  // Optional access gate only. Mobile binaries cannot protect secrets.
  static const appSecret = String.fromEnvironment('IELTSPRO_APP_SECRET');
  static bool get hasBackend => backendUrl.trim().isNotEmpty;
}
