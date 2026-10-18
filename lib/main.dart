import 'package:flutter/material.dart';

import 'core/service_locator.dart';
import 'core/theme.dart';
import 'screens/main_shell.dart';
import 'screens/qa_screen.dart';
import 'screens/rapid_fire_screen.dart';
import 'screens/speaking_setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Services.init();
  runApp(const IELTSProApp());
}

/// IELTSPro root: green Material 3 theme (light + dark) and named routes.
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
            '/qa': (_) => const QaScreen(),
            '/speaking': (_) => const SpeakingSetupScreen(),
            '/rapidfire': (_) => const RapidFireScreen(),
          },
        );
      },
    );
  }
}
