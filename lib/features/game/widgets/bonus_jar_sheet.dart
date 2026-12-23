import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/services/audio_service.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/state/providers.dart';

class BonusJarSheet extends ConsumerWidget {
  const BonusJarSheet({
    super.key,
    required this.level,
  });

  final LevelModel level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final content = ref.watch(gameContentProvider).value;
    final foundBonus = progress.bonusWordsFor(level.id).toList()..sort();
    final jarCount = progress.bonusJarCount;
    final target = GameConstants.bonusJarThreshold;
    final ratio = (jarCount / target).clamp(0.0, 1.0);
    final canCollect = progress.canCollectBonusJar;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: level.palette.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Bonus Words Jar',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkDark,
                    ),
                  ),
                ),
                Text(
                  '$jarCount / $target',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.inkDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 14,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  canCollect ? AppTheme.coinGold : level.palette.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              canCollect
                  ? 'Jar full! Claim +${GameConstants.bonusJarReward} coins now.'
                  : 'Discover ${target - jarCount} more extra word${(target - jarCount) == 1 ? '' : 's'} to earn +${GameConstants.bonusJarReward} coins.',
              style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            if (canCollect) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.coinGold,
                  foregroundColor: AppTheme.inkDark,
                ),
                onPressed: () async {
                  final reward = await ref
                      .read(progressProvider.notifier)
                      .collectBonusJarReward();
                  if (reward > 0) {
                    ref.read(audioServiceProvider).play(
                          SfxEvent.coinCollect,
                          enabled: progress.soundEnabled,
                        );
                    ref
                        .read(hapticsServiceProvider)
                        .celebrate(enabled: progress.hapticsEnabled);
                  }
                },
                icon: const Icon(Icons.stars_rounded),
                label: const Text('Collect +${GameConstants.bonusJarReward} Coins'),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Found in this puzzle (${foundBonus.length})',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppTheme.inkDark,
              ),
            ),
            const SizedBox(height: 10),
            if (foundBonus.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Try valid words that are not in the crossword to fill this jar!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.inkMuted, fontSize: 13),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final word in foundBonus)
                    ActionChip(
                      label: Text(
                        word,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      backgroundColor: level.palette.primary.withValues(alpha: 0.12),
                      onPressed: () {
                        final meta = content?.findMeta(word);
                        if (meta == null) return;
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            title: Text(
                              word,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: level.palette.accent,
                              ),
                            ),
                            content: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (meta.meaning.trim().isNotEmpty)
                                    Text(
                                      meta.meaning,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppTheme.inkDark,
                                        height: 1.35,
                                      ),
                                    ),
                                  if (meta.synonyms.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    _BonusDetailRow(
                                      badge: 'SYN',
                                      color: AppTheme.successTeal,
                                      text: meta.synonyms.join(', '),
                                    ),
                                  ],
                                  if (meta.antonyms.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _BonusDetailRow(
                                      badge: 'ANT',
                                      color: AppTheme.errorCoral,
                                      text: meta.antonyms.join(', '),
                                    ),
                                  ],
                                  if (meta.example.trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _BonusDetailRow(
                                      badge: 'EX',
                                      color: AppTheme.coinGoldDark,
                                      text: meta.example.replaceAll(
                                        '____',
                                        word.toLowerCase(),
                                      ),
                                      italic: true,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
          ],
        ),
        ),
      ),
    );
  }
}

class _BonusDetailRow extends StatelessWidget {
  const _BonusDetailRow({
    required this.badge,
    required this.color,
    required this.text,
    this.italic = false,
  });

  final String badge;
  final Color color;
  final String text;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            badge,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.inkDark,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
