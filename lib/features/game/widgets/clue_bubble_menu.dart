import 'package:flutter/material.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class ClueBubbleAction {
  const ClueBubbleAction({
    required this.label,
    required this.badge,
    required this.icon,
    required this.onTap,
    this.isAccent = false,
    this.isUnlocked = false,
    this.isDisabled = false,
  });

  final String label;
  final String badge;
  final IconData icon;
  final VoidCallback onTap;
  final bool isAccent;
  final bool isUnlocked;
  final bool isDisabled;
}

/// Floating speed-dial bubble menu rising cleanly above the Clues button
/// over a soft dimmed backdrop.
class ClueBubbleMenu extends StatefulWidget {
  const ClueBubbleMenu({
    super.key,
    required this.targetWord,
    required this.unlockedClues,
    required this.revealCost,
    required this.coins,
    required this.onSelectClue,
    required this.onRevealLetter,
    required this.onClose,
  });

  /// Currently highlighted unsolved word, or null if none is selected yet.
  final CrosswordWord? targetWord;
  final Set<ClueType> unlockedClues;
  final int revealCost;
  final int coins;
  final ValueChanged<ClueType> onSelectClue;
  final VoidCallback onRevealLetter;
  final VoidCallback onClose;

  @override
  State<ClueBubbleMenu> createState() => _ClueBubbleMenuState();
}

class _ClueBubbleMenuState extends State<ClueBubbleMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _closeWith(VoidCallback after) async {
    await _controller.reverse();
    if (!mounted) return;
    widget.onClose();
    after();
  }

  ClueBubbleAction _clueItem(ClueType type, IconData icon) {
    final target = widget.targetWord;
    final unlocked = target != null && widget.unlockedClues.contains(type);
    final unavailable = target != null && !target.meta.hasClue(type);

    final badge = unavailable
        ? 'N/A'
        : (unlocked ? '✓' : '${type.cost}');

    return ClueBubbleAction(
      label: type.label,
      badge: badge,
      icon: icon,
      isUnlocked: unlocked,
      isDisabled: unavailable,
      onTap: () => _closeWith(() => widget.onSelectClue(type)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actions = <ClueBubbleAction>[
      ClueBubbleAction(
        label: 'Reveal Letter',
        badge: '${widget.revealCost}',
        icon: Icons.visibility_rounded,
        isAccent: true,
        onTap: () => _closeWith(widget.onRevealLetter),
      ),
      _clueItem(ClueType.example, Icons.format_quote_rounded),
      _clueItem(ClueType.antonym, Icons.swap_horiz_rounded),
      _clueItem(ClueType.synonym, Icons.compare_arrows_rounded),
      _clueItem(ClueType.meaning, Icons.menu_book_rounded),
    ];

    final target = widget.targetWord;

    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOutCubic.transform(_controller.value);
          return Stack(
            children: [
              // Soft dimmed backdrop — tap anywhere to dismiss menu
              GestureDetector(
                onTap: () => _closeWith(() {}),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.50 * t),
                ),
              ),

              // Vertical speed-dial stack anchored bottom-right above Clues button
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16, bottom: 26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (target != null)
                          Opacity(
                            opacity: t,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10, right: 2),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.coinGold.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '${target.length}-letter word selected',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                            ),
                          ),
                        for (var i = 0; i < actions.length; i++)
                          _AnimatedBubbleRow(
                            action: actions[i],
                            progress: _stagger(i, actions.length),
                          ),
                        const SizedBox(height: 10),
                        // Close X button anchored in place of the Clues button
                        Transform.scale(
                          scale: 0.85 + 0.15 * t,
                          child: Material(
                            color: const Color(0xFF262A34),
                            borderRadius: BorderRadius.circular(18),
                            elevation: 6,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _closeWith(() {}),
                              child: const SizedBox(
                                width: 54,
                                height: 54,
                                child: Icon(
                                  Icons.close_rounded,
                                  color: AppTheme.coinGold,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _stagger(int index, int total) {
    // Animate bottom bubbles slightly before top bubbles for a natural rise.
    final reverseIndex = total - 1 - index;
    final start = reverseIndex * 0.08;
    final end = (start + 0.65).clamp(0.0, 1.0);
    final raw = ((_controller.value - start) / (end - start)).clamp(0.0, 1.0);
    return Curves.easeOutCubic.transform(raw);
  }
}

class _AnimatedBubbleRow extends StatelessWidget {
  const _AnimatedBubbleRow({
    required this.action,
    required this.progress,
  });

  final ClueBubbleAction action;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final disabled = action.isDisabled;
    final pillBg = action.isAccent
        ? const Color(0xFF2A2416)
        : const Color(0xFF1C1F26);
    final borderColor = action.isAccent
        ? AppTheme.coinGold.withValues(alpha: 0.70)
        : (action.isUnlocked
            ? AppTheme.successTeal.withValues(alpha: 0.75)
            : Colors.white.withValues(alpha: 0.16));
    final badgeColor = disabled
        ? Colors.white38
        : (action.isUnlocked
            ? AppTheme.successTeal
            : AppTheme.coinGold);

    return Opacity(
      opacity: progress * (disabled ? 0.55 : 1.0),
      child: Transform.translate(
        offset: Offset(0, (1 - progress) * 16),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: pillBg,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: action.onTap,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: borderColor, width: 1.0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          action.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          action.badge,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: pillBg,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: action.onTap,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor, width: 1.2),
                    ),
                    child: Icon(
                      action.icon,
                      size: 20,
                      color: action.isAccent
                          ? AppTheme.coinGold
                          : (action.isUnlocked
                              ? AppTheme.successTeal
                              : Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
