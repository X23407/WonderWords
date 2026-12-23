import 'package:flutter/material.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/data/models/level_model.dart';

class LevelCompleteDialog extends StatelessWidget {
  const LevelCompleteDialog({
    super.key,
    required this.level,
    required this.rewardEarned,
    required this.hasNextLevel,
    required this.onNextLevel,
    required this.onGoHome,
    this.isPractice = false,
  });

  final LevelModel level;
  final int rewardEarned;
  final bool hasNextLevel;
  final VoidCallback onNextLevel;
  final VoidCallback onGoHome;
  final bool isPractice;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.coinGold.withValues(alpha: 0.22),
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                size: 40,
                color: AppTheme.coinGoldDark,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isPractice
                  ? 'Practice Complete!'
                  : (level.isDaily
                      ? 'Daily Complete!'
                      : '${level.title} Complete!'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isPractice
                  ? '${level.title} • ${level.wonderTitle}'
                  : level.wonderTitle,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            if (rewardEarned > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.coinGold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, color: AppTheme.coinGoldDark),
                    const SizedBox(width: 6),
                    Text(
                      '+$rewardEarned Coins Earned',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppTheme.inkDark,
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Replayed for practice',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkMuted,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Text(
              isPractice
                  ? 'Played in fresh practice mode'
                  : '${level.words.length} words saved to your Dictionary',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final w in level.words)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: level.palette.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      w.word,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: level.palette.accent,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            if (hasNextLevel && !level.isDaily) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: level.palette.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: onNextLevel,
                  icon: Icon(
                    isPractice
                        ? Icons.shuffle_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                  label: Text(
                    isPractice ? 'Play Another Random' : 'Next Level',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: onGoHome,
                child: const Text('Back to Home'),
              ),
            ),
              ],
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Material(
              color: Colors.grey.shade100,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Review game',
                visualDensity: VisualDensity.compact,
                iconSize: 20,
                color: AppTheme.inkMuted,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
