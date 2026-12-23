import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/widgets/wonder_backdrop.dart';
import 'package:wow_clone/features/home/home_screen.dart';
import 'package:wow_clone/state/providers.dart';

class SplashOnboardingScreen extends ConsumerStatefulWidget {
  const SplashOnboardingScreen({
    super.key,
    this.isReplay = false,
  });

  final bool isReplay;

  @override
  ConsumerState<SplashOnboardingScreen> createState() =>
      _SplashOnboardingScreenState();
}

class _SplashOnboardingScreenState
    extends ConsumerState<SplashOnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const _slides = [
    (
      icon: Icons.gesture_rounded,
      title: 'Swipe to Form Words',
      body:
          'Connect letters on the circular wheel to fill the crossword grid. Tap the center button anytime to shuffle letters.',
    ),
    (
      icon: Icons.lightbulb_outline_rounded,
      title: 'Clues, Not Spoilers',
      body:
          'Need help? Spend local coins to unlock meanings, synonyms, antonyms, or examples — and reveal letters (starting at 30 coins) whenever you are stuck.',
    ),
    (
      icon: Icons.auto_awesome_rounded,
      title: 'Daily Puzzles & Bonus Jar',
      body:
          'Find extra words to fill your bonus jar, keep a Daily Puzzle streak, and grow your personal dictionary. Zero ads or tracking.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Returning users go straight through after a brief splash frame.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final progress = ref.read(progressProvider);
      if (!widget.isReplay && progress.onboardingSeen) {
        await Future<void>.delayed(const Duration(milliseconds: 550));
        if (!mounted) return;
        _goHome();
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(progressProvider.notifier).completeOnboarding();
    if (!mounted) return;
    if (widget.isReplay) {
      Navigator.of(context).pop();
    } else {
      _goHome();
    }
  }

  void _goHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final showSplashOnly = !widget.isReplay && progress.onboardingSeen;

    const splashPalette = WonderPalette(
      primary: Color(0xFF1E6F9F),
      secondary: Color(0xFF7BC8E2),
      accent: Color(0xFF0E3F60),
      bgTop: Color(0xFFF6D5A7),
      bgBottom: Color(0xFF1E6F9F),
      silhouette: 'pyramids',
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayForBackground(
        topColor: splashPalette.bgTop,
        bottomColor: splashPalette.bgBottom,
      ),
      child: Scaffold(
        body: WonderBackdrop(
          palette: splashPalette,
        child: SafeArea(
          child: showSplashOnly
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/icon/app_icon.png',
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        GameConstants.appName,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        GameConstants.appSubtitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _finishOnboarding,
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.inkDark,
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _slides.length,
                          onPageChanged: (idx) => setState(() => _pageIndex = idx),
                          itemBuilder: (context, index) {
                            final slide = _slides[index];
                            return Center(
                              child: Container(
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(28),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 80,
                                      height: 80,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFF1E6F9F)
                                            .withValues(alpha: 0.12),
                                      ),
                                      child: Icon(
                                        slide.icon,
                                        size: 40,
                                        color: const Color(0xFF1E6F9F),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      slide.title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.inkDark,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      slide.body,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: AppTheme.inkMuted,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _slides.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: _pageIndex == i ? 26 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: _pageIndex == i
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.inkDark,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          onPressed: () {
                            if (_pageIndex < _slides.length - 1) {
                              _pageController.nextPage(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
                              );
                            } else {
                              _finishOnboarding();
                            }
                          },
                          child: Text(
                            _pageIndex < _slides.length - 1
                                ? 'Next'
                                : (widget.isReplay ? 'Done' : 'Start Playing'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
      ),
    );
  }
}
