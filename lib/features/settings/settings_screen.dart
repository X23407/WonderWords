import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/widgets/wonder_backdrop.dart';
import 'package:wow_clone/features/splash/splash_onboarding_screen.dart';
import 'package:wow_clone/state/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const String _issuesBaseUrl =
      'https://github.com/X23407/WonderWords/issues/new';

  Future<void> _openBugReport(
    BuildContext context, {
    required int currentLevelNumber,
  }) async {
    final platform = Theme.of(context).platform.name;
    final body = [
      '### Describe the bug or word suggestion',
      'What happened, and what did you expect?',
      '',
      '### App Info (non-personal)',
      '- App: ${GameConstants.appName} v1.0.0',
      '- Current level: $currentLevelNumber',
      '- Platform: $platform',
    ].join('\n');

    final uri = Uri.parse(_issuesBaseUrl).replace(
      queryParameters: {
        'title': '[Bug] ',
        'body': body,
      },
    );

    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } on MissingPluginException {
      launched = false;
      if (context.mounted) {
        await Clipboard.setData(ClipboardData(text: uri.toString()));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Rebuild/restart the app once to enable browser launch. Link copied!',
            ),
          ),
        );
        return;
      }
    } catch (_) {
      launched = false;
    }

    if (!launched && context.mounted) {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open browser. GitHub Issues link copied!'),
        ),
      );
    }
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Reset all progress?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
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
        const SnackBar(content: Text('Progress reset. Ready for Level 1!')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final notifier = ref.read(progressProvider.notifier);

    // Derive active chapter theme in O(1) without triggering puzzle generation.
    var currentLevelNumber = 1;
    while (progress
        .isLevelCompleted(LevelGenerator.idForNumber(currentLevelNumber))) {
      currentLevelNumber++;
    }
    final theme = WonderPalette.themeForLevel(currentLevelNumber);
    final palette = theme.palette;
    final headerInk = palette.bgTop.computeLuminance() < 0.45
        ? Colors.white
        : AppTheme.inkDark;
    final sectionLabelColor = palette.bgTop.computeLuminance() < 0.45
        ? Colors.white.withValues(alpha: 0.90)
        : palette.accent;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayForBackground(
        topColor: palette.bgTop,
        bottomColor: palette.bgBottom,
      ),
      child: Scaffold(
        body: WonderBackdrop(
          palette: palette,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Game-matched header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Material(
                          color: Colors.white.withValues(alpha: 0.90),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'Back',
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: AppTheme.inkDark,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Settings',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: headerInk,
                                ),
                              ),
                              Text(
                                theme.title,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: headerInk.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                      children: [
                        _SectionCard(
                          title: 'Preferences',
                          labelColor: sectionLabelColor,
                          children: [
                            SwitchListTile(
                              secondary: _IconBadge(
                                icon: Icons.volume_up_rounded,
                                color: palette.primary,
                              ),
                              activeThumbColor: Colors.white,
                              activeTrackColor: palette.primary,
                              title: const Text(
                                'Sound effects',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              subtitle: const Text(
                                'Audio hook ready for custom SFX files',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                              value: progress.soundEnabled,
                              onChanged: notifier.toggleSound,
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                            SwitchListTile(
                              secondary: _IconBadge(
                                icon: Icons.vibration_rounded,
                                color: palette.primary,
                              ),
                              activeThumbColor: Colors.white,
                              activeTrackColor: palette.primary,
                              title: const Text(
                                'Haptics',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              subtitle: const Text(
                                'Subtle vibration while swiping letters',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                              value: progress.hapticsEnabled,
                              onChanged: notifier.toggleHaptics,
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _IconBadge(
                                        icon: Icons.timer_outlined,
                                        color: palette.primary,
                                      ),
                                      const SizedBox(width: 14),
                                      const Expanded(
                                        child: Text(
                                          'Message display time',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15.5,
                                            color: AppTheme.inkDark,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.primary
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '${progress.toastDurationSeconds}s',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: palette.accent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(left: 50, top: 2),
                                    child: Text(
                                      'How long in-game feedback stays visible',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.inkMuted,
                                      ),
                                    ),
                                  ),
                                  SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: palette.primary,
                                      inactiveTrackColor: palette.primary
                                          .withValues(alpha: 0.20),
                                      thumbColor: palette.accent,
                                      overlayColor: palette.primary
                                          .withValues(alpha: 0.16),
                                      valueIndicatorColor: palette.accent,
                                    ),
                                    child: Slider(
                                      value: progress.toastDurationSeconds
                                          .toDouble(),
                                      min: GameConstants.minToastSeconds
                                          .toDouble(),
                                      max: GameConstants.maxToastSeconds
                                          .toDouble(),
                                      divisions: GameConstants.maxToastSeconds -
                                          GameConstants.minToastSeconds,
                                      label: '${progress.toastDurationSeconds}s',
                                      onChanged: (value) => notifier
                                          .setToastDurationSeconds(
                                              value.round()),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'Guide & Data',
                          labelColor: sectionLabelColor,
                          children: [
                            ListTile(
                              leading: _IconBadge(
                                icon: Icons.explore_outlined,
                                color: palette.primary,
                              ),
                              title: const Text(
                                'Replay onboarding',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: AppTheme.inkMuted,
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SplashOnboardingScreen(
                                    isReplay: true,
                                  ),
                                ),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                            ListTile(
                              leading: _IconBadge(
                                icon: Icons.bug_report_outlined,
                                color: palette.primary,
                              ),
                              title: const Text(
                                'Report a bug / feedback',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              subtitle: const Text(
                                'Opens GitHub Issues in your browser',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                              trailing: const Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                                color: AppTheme.inkMuted,
                              ),
                              onTap: () => _openBugReport(
                                context,
                                currentLevelNumber: currentLevelNumber,
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                            ListTile(
                              leading: const _IconBadge(
                                icon: Icons.delete_outline_rounded,
                                color: AppTheme.errorCoral,
                              ),
                              title: const Text(
                                'Reset progress',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.errorCoral,
                                ),
                              ),
                              subtitle: const Text(
                                'Start fresh from Level 1',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                              onTap: () => _confirmReset(context, ref),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'About',
                          labelColor: sectionLabelColor,
                          children: [
                            const ListTile(
                              leading: _IconBadge(
                                icon: Icons.verified_user_outlined,
                                color: AppTheme.successTeal,
                              ),
                              title: Text(
                                '100% Ad-Free & Offline-First',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              subtitle: Text(
                                'No ads, no analytics, no tracking SDKs, no in-app purchases. All progress stays on your device.',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                            ),
                            Divider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                              color: palette.primary.withValues(alpha: 0.12),
                            ),
                            ListTile(
                              leading: _IconBadge(
                                icon: Icons.info_outline_rounded,
                                color: palette.primary,
                              ),
                              title: const Text(
                                GameConstants.appName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                              subtitle: const Text(
                                '10 chapters (Levels 1–100) + Endless Horizon.\nBuilt with offline WordNet vocabulary.',
                                style: TextStyle(color: AppTheme.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ],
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

class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.icon,
    required this.color,
  });

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.labelColor,
    required this.children,
  });

  final String title;
  final Color labelColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: labelColor,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}
