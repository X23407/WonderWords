import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const Color surfaceCream = Color(0xFFFFFBF4);
  static const Color inkDark = Color(0xFF1E2430);
  static const Color inkMuted = Color(0xFF5D6778);
  static const Color coinGold = Color(0xFFF5B72F);
  static const Color coinGoldDark = Color(0xFFB87B0A);
  static const Color successTeal = Color(0xFF2A9D8F);
  static const Color errorCoral = Color(0xFFE05A47);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1E6F9F),
      brightness: Brightness.light,
      surface: surfaceCream,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceCream,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: inkDark,
        titleTextStyle: TextStyle(
          color: inkDark,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.92),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}
