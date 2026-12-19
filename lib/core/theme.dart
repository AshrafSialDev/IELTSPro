import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final night = brightness == Brightness.dark;
    const navy = Color(0xff0f172a);
    const blue = Color(0xff2563eb);
    final surface = night ? const Color(0xff18243a) : Colors.white;
    final canvas = night ? const Color(0xff0b1324) : const Color(0xfff8fafc);
    final border = night ? const Color(0xff314259) : const Color(0xffe2e8f0);
    final colors = ColorScheme.fromSeed(seedColor: blue, brightness: brightness)
        .copyWith(
          surface: surface,
          onSurface: night ? const Color(0xfff8fafc) : navy,
          primary: night ? const Color(0xff97bcff) : blue,
          onPrimary: night ? navy : Colors.white,
          secondary: night ? const Color(0xff5eead4) : const Color(0xff0f766e),
          onSurfaceVariant: night
              ? const Color(0xffb9c8de)
              : const Color(0xff475569),
          outlineVariant: border,
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'Arial', 'sans-serif'],
    );
    final type = base.textTheme;
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      textTheme: type.copyWith(
        headlineSmall: type.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -.7,
        ),
        titleLarge: type.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
        titleMedium: type.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
        ),
        titleSmall: type.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        bodyMedium: type.bodyMedium?.copyWith(height: 1.5),
        labelLarge: type.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: canvas,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: type.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        margin: EdgeInsets.zero,
        elevation: 1,
        shadowColor: navy.withValues(alpha: .14),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: border),
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: surface,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          type.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colors.outline),
          borderRadius: BorderRadius.circular(14),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: rounded,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: rounded,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
    );
  }
}
