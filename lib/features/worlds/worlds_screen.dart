import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/widgets/coin_pill.dart';
import 'package:wow_clone/features/game/game_screen.dart';
import 'package:wow_clone/state/providers.dart';

class WorldsScreen extends ConsumerWidget {
  const WorldsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentAsync = ref.watch(gameContentProvider);
    final progress = ref.watch(progressProvider);

    return Scaffold(
      backgroundColor: AppTheme.surfaceCream,
      appBar: AppBar(
        title: const Text('Wonders & Levels'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: CoinPill(coins: progress.coins, compact: true),
          ),
        ],
      ),
      body: contentAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (content) {
          final currentLevel = resolveCurrentLevel(content, progress);

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            itemCount: content.wonders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final wonder = content.wonders[index];
              final completedInWonder = wonder.levels
                  .where((l) => progress.isLevelCompleted(l.id))
                  .length;

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: wonder.palette.primary.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Chapter header band
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            wonder.palette.primary,
                            wonder.palette.accent,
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
                                  wonder.title,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  wonder.subtitle,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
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
                              '$completedInWonder / ${wonder.levels.length}',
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

                    // Level buttons grid
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final level in wonder.levels)
                            _LevelNodeButton(
                              number: level.number,
                              wordCount: level.words.length,
                              completed: progress.isLevelCompleted(level.id),
                              unlocked: isLevelUnlocked(content, progress, level),
                              isCurrent: level.id == currentLevel.id &&
                                  !progress.isLevelCompleted(level.id),
                              primaryColor: wonder.palette.primary,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => GameScreen(level: level),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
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
  });

  final int number;
  final int wordCount;
  final bool completed;
  final bool unlocked;
  final bool isCurrent;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = completed
        ? primaryColor.withValues(alpha: 0.14)
        : (isCurrent
            ? AppTheme.coinGold.withValues(alpha: 0.25)
            : (unlocked ? Colors.grey.shade100 : Colors.grey.shade100));

    final borderColor = completed
        ? primaryColor
        : (isCurrent ? AppTheme.coinGoldDark : Colors.grey.shade300);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: unlocked ? onTap : null,
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: unlocked ? borderColor : Colors.grey.shade200,
              width: (completed || isCurrent) ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!unlocked)
                Icon(Icons.lock_rounded, size: 20, color: Colors.grey.shade400)
              else if (completed)
                Icon(Icons.check_circle_rounded, size: 18, color: primaryColor)
              else
                Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: isCurrent ? AppTheme.inkDark : AppTheme.inkDark,
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                unlocked
                    ? (completed ? 'L$number • ✓' : '$wordCount words')
                    : 'L$number',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: unlocked ? AppTheme.inkMuted : Colors.grey.shade400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
