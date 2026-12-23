import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  const AppTheme._();

  static const Color surfaceCream = Color(0xFFFFFBF4);
  static const Color inkDark = Color(0xFF1E2430);
  static const Color inkMuted = Color(0xFF5D6778);
  static const Color coinGold = Color(0xFFF5B72F);
  static const Color coinGoldDark = Color(0xFFB87B0A);
  static const Color successTeal = Color(0xFF2A9D8F);
  static const Color errorCoral = Color(0xFFE05A47);

  /// Status & navigation bar style for light cream screens (Worlds, Dictionary, Settings).
  static SystemUiOverlayStyle lightSystemOverlay() {
    return const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: surfaceCream,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    );
  }

  /// Dynamically picks dark or light system bar icons based on background luminance.
  static SystemUiOverlayStyle overlayForBackground({
    required Color topColor,
    required Color bottomColor,
  }) {
    final topIsLight = topColor.computeLuminance() > 0.45;
    final bottomIsLight = bottomColor.computeLuminance() > 0.45;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: topIsLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: topIsLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          bottomIsLight ? Brightness.dark : Brightness.light,
    );
  }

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
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceCream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: true,
        foregroundColor: inkDark,
        systemOverlayStyle: lightSystemOverlay(),
        titleTextStyle: const TextStyle(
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
