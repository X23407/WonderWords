import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/widgets/coin_pill.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/features/game/game_screen.dart';
import 'package:wow_clone/state/providers.dart';

class WorldsScreen extends ConsumerWidget {
  const WorldsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentAsync = ref.watch(gameContentProvider);
    final progress = ref.watch(progressProvider);
    final contentValue = contentAsync.value;
    final hasCompletedLevel = contentValue != null &&
        progress.completedLevelIds.any((id) => id.startsWith('level_'));

    return Scaffold(
      backgroundColor: AppTheme.surfaceCream,
      appBar: AppBar(
        title: const Text('Chapters & Levels'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CoinPill(coins: progress.coins, compact: true),
          ),
        ],
      ),
      floatingActionButton: hasCompletedLevel
          ? FloatingActionButton(
              tooltip: 'Replay random completed level',
              shape: const CircleBorder(),
              backgroundColor: AppTheme.coinGold,
              foregroundColor: AppTheme.inkDark,
              elevation: 4,
              onPressed: () async {
                final picked = pickRandomCompletedLevel(
                  contentValue,
                  progress,
                );
                if (picked == null) return;
                await ref
                    .read(progressProvider.notifier)
                    .recordRecentReplay(picked.id);
                if (!context.mounted) return;
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => GameScreen(
                      level: picked,
                      isPractice: true,
                    ),
                  ),
                );
              },
              child: const Icon(Icons.shuffle_rounded, size: 28),
            )
          : null,
      body: SafeArea(
        top: false,
        child: contentAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error: $err')),
          data: (content) {
            // Compute current level number in O(1) without generating puzzles on screen open.
            var currentLevelNumber = 1;
            while (progress.isLevelCompleted(
                LevelGenerator.idForNumber(currentLevelNumber))) {
              currentLevelNumber++;
            }
            final chapterCount = WonderPalette.campaignChapterCount;

            // Show all 10 campaign chapters (L1–100) + the Endless Horizon card (L101+).
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: chapterCount + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, idx) {
                if (idx == chapterCount) {
                  final nextEndlessNumber =
                      currentLevelNumber > WonderPalette.campaignLevelCount
                          ? currentLevelNumber
                          : WonderPalette.campaignLevelCount + 1;
                  return RepaintBoundary(
                    child: _EndlessHorizonCard(
                      progress: progress,
                      nextEndlessNumber: nextEndlessNumber,
                      onPlayEndless: () {
                        final endlessLevel = content.level(nextEndlessNumber);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GameScreen(level: endlessLevel),
                          ),
                        );
                      },
                    ),
                  );
                }

                final startLevel = idx * WonderPalette.levelsPerChapter + 1;
                final levelNumbers = List.generate(
                  WonderPalette.levelsPerChapter,
                  (i) => startLevel + i,
                );
                final theme = WonderPalette.chapters[idx];
                final completedCount = levelNumbers
                    .where((n) =>
                        progress.isLevelCompleted(LevelGenerator.idForNumber(n)))
                    .length;

                return RepaintBoundary(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: theme.palette.primary.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(23),
                            ),
                            gradient: LinearGradient(
                              colors: [
                                theme.palette.primary,
                                theme.palette.accent,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Chapter ${idx + 1} • ${theme.title}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    idx == 0
                                        ? 'Easy onboarding • ${theme.subtitle}'
                                        : 'L$startLevel–${startLevel + WonderPalette.levelsPerChapter - 1} • ${theme.subtitle}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '$completedCount / ${WonderPalette.levelsPerChapter}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                for (var i = 0; i < 5; i++) ...[
                                  if (i > 0) const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildLevelNode(
                                      context: context,
                                      content: content,
                                      progress: progress,
                                      currentLevelNumber: currentLevelNumber,
                                      levelNumber: levelNumbers[i],
                                      primaryColor: theme.palette.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                for (var i = 5; i < 10; i++) ...[
                                  if (i > 5) const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildLevelNode(
                                      context: context,
                                      content: content,
                                      progress: progress,
                                      currentLevelNumber: currentLevelNumber,
                                      levelNumber: levelNumbers[i],
                                      primaryColor: theme.palette.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildLevelNode({
    required BuildContext context,
    required GameContent content,
    required GameProgress progress,
    required int currentLevelNumber,
    required int levelNumber,
    required Color primaryColor,
  }) {
    final id = LevelGenerator.idForNumber(levelNumber);
    final completed = progress.isLevelCompleted(id);
    final isCurrent = levelNumber == currentLevelNumber && !completed;
    final unlocked = levelNumber == 1 ||
        completed ||
        isCurrent ||
        progress.isLevelCompleted(LevelGenerator.idForNumber(levelNumber - 1));
    // Never generate puzzles on the UI thread while scrolling; read cache only.
    final cachedCount = content.cachedWordCount(levelNumber);

    return _LevelNodeButton(
      number: levelNumber,
      wordCount: cachedCount ?? 0,
      completed: completed,
      unlocked: unlocked,
      isCurrent: isCurrent,
      isPeak: LevelProfile.forLevel(levelNumber).isChapterPeak,
      primaryColor: primaryColor,
      onTap: () {
        final target = content.level(levelNumber);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GameScreen(level: target),
          ),
        );
      },
    );
  }
}

class _EndlessHorizonCard extends StatelessWidget {
  const _EndlessHorizonCard({
    required this.progress,
    required this.nextEndlessNumber,
    required this.onPlayEndless,
  });

  final GameProgress progress;
  final int nextEndlessNumber;
  final VoidCallback onPlayEndless;

  @override
  Widget build(BuildContext context) {
    final unlocked = progress.isEndlessUnlocked;
    const theme = WonderPalette.endlessTheme;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: theme.palette.primary.withValues(alpha: unlocked ? 0.30 : 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(23),
              ),
              gradient: LinearGradient(
                colors: [Color(0xFF103744), Color(0xFF071E26)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: unlocked
                        ? AppTheme.coinGold.withValues(alpha: 0.22)
                        : Colors.white.withValues(alpha: 0.12),
                  ),
                  child: Icon(
                    unlocked
                        ? Icons.all_inclusive_rounded
                        : Icons.lock_outline_rounded,
                    color: unlocked ? AppTheme.coinGold : Colors.white70,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Endless Horizon',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        unlocked
                            ? 'Beyond Level 100 • Your freedom'
                            : 'Unlocks after Chapter 10 (Level 100)',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.80),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Every landmark is behind you — now the horizon is yours. Wander freely, sharpen your streak, and play at your own pace.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    fontStyle: FontStyle.italic,
                    color: unlocked ? AppTheme.inkDark : AppTheme.inkMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _EndlessStatPill(
                      label: 'Cleared',
                      value: '${progress.endlessLevelsCleared}',
                      color: theme.palette.primary,
                    ),
                    const SizedBox(width: 8),
                    _EndlessStatPill(
                      label: 'No-Hint Streak',
                      value: '${progress.endlessNoHintStreak}',
                      color: AppTheme.successTeal,
                    ),
                    const SizedBox(width: 8),
                    _EndlessStatPill(
                      label: 'Best Streak',
                      value: '${progress.bestEndlessNoHintStreak}',
                      color: AppTheme.coinGoldDark,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (unlocked)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.coinGold,
                      foregroundColor: AppTheme.inkDark,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: onPlayEndless,
                    icon: const Icon(Icons.explore_rounded),
                    label: Text(
                      'Continue Endless (Level $nextEndlessNumber)',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'Clear Chapter 10 (Level 100) to unlock your freedom',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EndlessStatPill extends StatelessWidget {
  const _EndlessStatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelNodeButton extends StatelessWidget {
  const _LevelNodeButton({
    required this.number,
    required this.wordCount,
    required this.completed,
    required this.unlocked,
    required this.isCurrent,
    required this.primaryColor,
    required this.onTap,
    this.isPeak = false,
  });

  final int number;
  final int wordCount;
  final bool completed;
  final bool unlocked;
  final bool isCurrent;
  final bool isPeak;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = completed
        ? primaryColor.withValues(alpha: 0.14)
        : (isCurrent
            ? AppTheme.coinGold.withValues(alpha: 0.25)
            : Colors.grey.shade100);

    final borderColor = completed
        ? primaryColor
        : (isCurrent ? AppTheme.coinGoldDark : Colors.grey.shade300);

    final labelText = unlocked
        ? (completed
            ? 'L$number • ✓'
            : (wordCount > 0 ? '$wordCount words' : 'Play'))
        : 'L$number';

    final body = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!unlocked)
          Icon(Icons.lock_rounded, size: 19, color: Colors.grey.shade400)
        else if (completed)
          Icon(Icons.check_circle_rounded, size: 18, color: primaryColor)
        else
          Text(
            '$number',
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: AppTheme.inkDark,
            ),
          ),
        const SizedBox(height: 2),
        Text(
          labelText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: unlocked ? AppTheme.inkMuted : Colors.grey.shade400,
          ),
        ),
      ],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: unlocked ? onTap : null,
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: unlocked ? borderColor : Colors.grey.shade200,
            width: (completed || isCurrent) ? 2 : 1,
          ),
        ),
        child: isPeak
            ? Stack(
                alignment: Alignment.center,
                children: [
                  body,
                  const Positioned(
                    top: 4,
                    right: 4,
                    child: Icon(
                      Icons.star_rounded,
                      size: 13,
                      color: AppTheme.coinGoldDark,
                    ),
                  ),
                ],
              )
            : body,
      ),
    );
  }
}
