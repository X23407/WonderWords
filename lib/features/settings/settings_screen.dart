import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/features/splash/splash_onboarding_screen.dart';
import 'package:wow_clone/state/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset all progress?'),
        content: const Text(
          'This clears completed levels, unlocked clues, bonus jar, learned dictionary words, and restores your starting coins.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorCoral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(progressProvider.notifier).resetAllProgress();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Progress reset to default blueprint state.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final notifier = ref.read(progressProvider.notifier);

    return Scaffold(
      backgroundColor: AppTheme.surfaceCream,
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _SectionCard(
            title: 'Preferences',
            children: [
              SwitchListTile(
                title: const Text(
                  'Sound effects',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Audio hook ready for custom SFX files'),
                value: progress.soundEnabled,
                onChanged: notifier.toggleSound,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text(
                  'Haptics',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Subtle vibration while swiping letters'),
                value: progress.hapticsEnabled,
                onChanged: notifier.toggleHaptics,
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Message display time',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${progress.toastDurationSeconds}s',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'How long in-game feedback text stays visible',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    Slider(
                      value: progress.toastDurationSeconds.toDouble(),
                      min: GameConstants.minToastSeconds.toDouble(),
                      max: GameConstants.maxToastSeconds.toDouble(),
                      divisions: GameConstants.maxToastSeconds -
                          GameConstants.minToastSeconds,
                      label: '${progress.toastDurationSeconds}s',
                      onChanged: (value) =>
                          notifier.setToastDurationSeconds(value.round()),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Guide & Data',
            children: [
              ListTile(
                leading: const Icon(Icons.explore_outlined),
                title: const Text(
                  'Replay onboarding',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SplashOnboardingScreen(isReplay: true),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.errorCoral,
                ),
                title: const Text(
                  'Reset progress',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.errorCoral,
                  ),
                ),
                subtitle: const Text('Start fresh from Level 1'),
                onTap: () => _confirmReset(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'About Blueprint',
            children: [
              const ListTile(
                leading: Icon(Icons.verified_user_outlined,
                    color: AppTheme.successTeal),
                title: Text(
                  '100% Ad-Free & Offline-First',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'No ads, no analytics, no tracking SDKs, no in-app purchases. All data lives locally in JSON assets and SharedPreferences.',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text(
                  GameConstants.appName,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  '${GameConstants.appSubtitle}\nEdit assets/data/wonders.json to customize chapters & words.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: AppTheme.inkMuted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}
