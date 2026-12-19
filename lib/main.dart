import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/practice_screen.dart';

import 'core/service_locator.dart';
import 'core/theme.dart';
import 'screens/ai_chat_screen.dart';
import 'screens/main_shell.dart';
import 'screens/settings_screen.dart';
import 'screens/qa_screen.dart';
import 'screens/rapid_fire_screen.dart';
import 'screens/speaking_setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('assets/Inter-OFL.txt'));
  });
  await Services.init();
  runApp(const IELTSProApp());
}

/// IELTSPro root: Material 3 theme (light + dark) and named routes.
class IELTSProApp extends StatelessWidget {
  const IELTSProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: Services.settings.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'IELTSPro',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          initialRoute: '/',
          routes: {
            '/': (_) => const MainShell(),
            '/settings': (_) => const SettingsScreen(),
            for (final name in ['writing', 'reading', 'listening', 'mock'])
              '/$name': (_) => PracticeScreen(module: name),
            '/tutor': (_) => const AiChatScreen(tutor: true),
            '/qa': (_) => const QaScreen(),
            '/speaking': (_) => const SpeakingSetupScreen(),
            '/rapidfire': (_) => const RapidFireScreen(),
            '/aichat': (_) => const AiChatScreen(),
          },
        );
      },
    );
  }
}
