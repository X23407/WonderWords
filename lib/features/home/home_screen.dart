import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/utils/date_key.dart';
import 'package:wow_clone/core/widgets/coin_pill.dart';
import 'package:wow_clone/core/widgets/wonder_backdrop.dart';
import 'package:wow_clone/features/dictionary/dictionary_screen.dart';
import 'package:wow_clone/features/game/game_screen.dart';
import 'package:wow_clone/features/settings/settings_screen.dart';
import 'package:wow_clone/features/worlds/worlds_screen.dart';
import 'package:wow_clone/state/providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentAsync = ref.watch(gameContentProvider);
    final progress = ref.watch(progressProvider);

    return contentAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Failed to load word data: $err'),
          ),
        ),
      ),
      data: (content) {
        final currentLevel = resolveCurrentLevel(content, progress);
        final todayKey = DateKey.today();
        final dailyDone = progress.completedDailyDates.contains(todayKey);
        final dailyPuzzle = content.dailyPuzzleForDate(DateTime.now(), todayKey);
        final doneCount = progress.completedLevelIds
            .where((id) => id.startsWith('level_'))
            .length;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlayForBackground(
            topColor: currentLevel.palette.bgTop,
            bottomColor: currentLevel.palette.bgBottom,
          ),
          child: Scaffold(
            body: WonderBackdrop(
            palette: currentLevel.palette,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top bar
                    Row(
                      children: [
                        CoinPill(coins: progress.coins),
                        const Spacer(),
                        _RoundIconBtn(
                          icon: Icons.menu_book_rounded,
                          tooltip: 'Dictionary',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const DictionaryScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _RoundIconBtn(
                          icon: Icons.settings_rounded,
                          tooltip: 'Settings',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(flex: 1),

                    // Brand & current wonder
                    Center(
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${currentLevel.wonderTitle.toUpperCase()}  •  $doneCount CLEARED',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: currentLevel.palette.accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            GameConstants.appName,
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.4,
                              shadows: [
                                Shadow(
                                  color: Color(0x33000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Ad-free word puzzle blueprint',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(flex: 1),

                    // Primary Play Button
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: currentLevel.palette.accent,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GameScreen(level: currentLevel),
                          ),
                        );
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.play_arrow_rounded,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'PLAY ${currentLevel.title.toUpperCase()}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Daily Puzzle card
                    Material(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(22),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => GameScreen(level: dailyPuzzle),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  color: dailyDone
                                      ? AppTheme.successTeal.withValues(alpha: 0.16)
                                      : AppTheme.coinGold.withValues(alpha: 0.24),
                                ),
                                child: Icon(
                                  dailyDone
                                      ? Icons.check_circle_rounded
                                      : Icons.calendar_today_rounded,
                                  color: dailyDone
                                      ? AppTheme.successTeal
                                      : AppTheme.coinGoldDark,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Daily Puzzle',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.inkDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      dailyDone
                                          ? 'Completed today • Streak: ${progress.dailyStreak}'
                                          : '${dailyPuzzle.title} • +${GameConstants.dailyPuzzleReward} coins',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.inkMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppTheme.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick links row: Worlds & Dictionary
                    Row(
                      children: [
                        Expanded(
                          child: _QuickTile(
                            icon: currentLevel.number >
                                    WonderPalette.campaignLevelCount
                                ? Icons.all_inclusive_rounded
                                : Icons.map_rounded,
                            label: currentLevel.number >
                                    WonderPalette.campaignLevelCount
                                ? 'Endless'
                                : 'Chapters',
                            subtitle: currentLevel.number >
                                    WonderPalette.campaignLevelCount
                                ? 'Level ${currentLevel.number}'
                                : 'Ch ${((currentLevel.number - 1) ~/ WonderPalette.levelsPerChapter) + 1} • L${currentLevel.number}',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const WorldsScreen(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _QuickTile(
                            icon: Icons.auto_stories_rounded,
                            label: 'Dictionary',
                            subtitle: '${progress.learnedWords.length} learned',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const DictionaryScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        );
      },
    );
  }
}

class _RoundIconBtn extends StatelessWidget {
  const _RoundIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.90),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, color: AppTheme.inkDark, size: 22),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.inkDark, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
