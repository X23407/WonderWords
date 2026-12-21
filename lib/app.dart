import 'package:flutter/material.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/widgets/responsive_shell.dart';
import 'package:wow_clone/features/splash/splash_onboarding_screen.dart';

class WonderWordsApp extends StatelessWidget {
  const WonderWordsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: GameConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      builder: (context, child) => ResponsiveShell(
        child: child ?? const SizedBox.shrink(),
      ),
      home: const SplashOnboardingScreen(),
    );
  }
}
