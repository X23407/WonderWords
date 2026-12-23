import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/crossword_generator.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/core/widgets/coin_pill.dart';
import 'package:wow_clone/core/widgets/wonder_backdrop.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/features/game/widgets/bonus_jar_sheet.dart';
import 'package:wow_clone/features/game/widgets/clue_bubble_menu.dart';
import 'package:wow_clone/features/game/widgets/crossword_board.dart';
import 'package:wow_clone/features/game/widgets/letter_wheel.dart';
import 'package:wow_clone/features/game/widgets/level_complete_dialog.dart';
import 'package:wow_clone/state/game_controller.dart';
import 'package:wow_clone/state/providers.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({
    super.key,
    required this.level,
    this.isPractice = false,
  });

  final LevelModel level;
  final bool isPractice;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  final GlobalKey _stackKey = GlobalKey();
  final Map<String, GlobalKey> _cluePillKeys = {};

  GameSessionKey get _sessionKey =>
      GameSessionKey(widget.level, isPractice: widget.isPractice);

  Set<String> _currentFoundWords() => widget.isPractice
      ? ref.read(gameSessionProvider(_sessionKey)).practiceFoundWords
      : ref.read(progressProvider).foundWordsFor(widget.level.id);

  Set<ClueType> _currentUnlockedClues(String word) => widget.isPractice
      ? (ref
              .read(gameSessionProvider(_sessionKey))
              .practiceUnlockedClues[word.toUpperCase()] ??
          const {})
      : ref.read(progressProvider).unlockedCluesFor(widget.level.id, word);

  String? _toastMessage;
  Color _toastColor = AppTheme.inkDark;
  int _toastToken = 0;
  bool _isClueMenuOpen = false;
  bool _isAutoScrollingRibbon = false;
  bool _isClosingClueOverlay = false;
  bool _pointerStartedOnOverlay = false;
  Offset? _pointerDownPos;
  String? _expandedClueWord;
  Rect? _expandedClueAnchor;

  void _collapseClue() {
    if (_expandedClueWord == null || _isClosingClueOverlay) return;
    setState(() => _isClosingClueOverlay = true);
  }

  void _finishCollapseClue() {
    if (!mounted) return;
    setState(() {
      _expandedClueWord = null;
      _expandedClueAnchor = null;
      _isClosingClueOverlay = false;
    });
  }

  void _handleScreenPointerDown(PointerDownEvent event) {
    _pointerDownPos = event.position;
  }

  void _handleScreenPointerMove(PointerMoveEvent event) {
    if (_expandedClueWord == null ||
        _isClosingClueOverlay ||
        _pointerStartedOnOverlay ||
        _pointerDownPos == null) {
      return;
    }
    if ((event.position - _pointerDownPos!).distance > 8.0) {
      _collapseClue();
    }
  }

  void _handleScreenPointerEnd(PointerEvent _) {
    _pointerDownPos = null;
    _pointerStartedOnOverlay = false;
  }

  Rect? _measurePillRect(String word) {
    final pillCtx = _cluePillKeys[word]?.currentContext;
    final stackCtx = _stackKey.currentContext;
    if (pillCtx == null || stackCtx == null) return null;
    final pillBox = pillCtx.findRenderObject() as RenderBox?;
    final stackBox = stackCtx.findRenderObject() as RenderBox?;
    if (pillBox == null || stackBox == null || !pillBox.hasSize) return null;
    final origin = pillBox.localToGlobal(Offset.zero, ancestor: stackBox);
    return origin & pillBox.size;
  }

  Future<void> _openOverlayAtPill(String word) async {
    final pillCtx = _cluePillKeys[word]?.currentContext;
    final stackCtx = _stackKey.currentContext;
    if (pillCtx == null || stackCtx == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openOverlayAtPill(word);
      });
      return;
    }

    final initialRect = _measurePillRect(word);
    final stackBox = stackCtx.findRenderObject() as RenderBox?;
    final stackW = stackBox?.size.width ?? double.infinity;

    // If the tapped pill is partially scrolled off-screen, smoothly bring it
    // into view first so the expanded overlay stays locked to its exact slot.
    if (initialRect != null &&
        (initialRect.left < 15.0 || initialRect.right > stackW - 15.0)) {
      _isAutoScrollingRibbon = true;
      try {
        await Scrollable.ensureVisible(
          pillCtx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
        );
      } finally {
        _isAutoScrollingRibbon = false;
      }
      if (!mounted) return;
    }

    final rect = _measurePillRect(word);
    if (rect == null || !mounted) return;
    setState(() {
      _expandedClueWord = word;
      _expandedClueAnchor = rect;
      _isClosingClueOverlay = false;
    });
  }

  void _toggleCluePill(String word) {
    if (_expandedClueWord == word && !_isClosingClueOverlay) {
      _collapseClue();
      return;
    }
    _openOverlayAtPill(word);
  }

  void _expandClueByWord(String word) {
    _openOverlayAtPill(word);
  }

  void _showToast(String message, {Color color = AppTheme.inkDark}) {
    final token = ++_toastToken;
    final durationSeconds = ref.read(progressProvider).toastDurationSeconds;
    setState(() {
      _toastMessage = message;
      _toastColor = color;
    });
    Future<void>.delayed(Duration(seconds: durationSeconds), () {
      if (!mounted || token != _toastToken) return;
      setState(() => _toastMessage = null);
    });
  }

  void _dismissToast() {
    ++_toastToken;
    setState(() => _toastMessage = null);
  }

  void _handleBackgroundTap() {
    if (_expandedClueWord != null) {
      _collapseClue();
      if (_toastMessage != null) {
        _dismissToast();
      }
      return;
    }
    if (_toastMessage != null) {
      _dismissToast();
      return;
    }
    // Next tap on empty space clears any highlighted blank word.
    ref.read(gameSessionProvider(_sessionKey).notifier).clearSelectedWord();
  }

  void _toggleClueMenu() {
    final activeLevel = ref.read(gameSessionProvider(_sessionKey)).level;
    final found = _currentFoundWords();
    final hasUnsolved = activeLevel.words.any((w) => !found.contains(w.word));
    if (!hasUnsolved) {
      _showToast('All words solved!', color: AppTheme.successTeal);
      return;
    }
    if (_expandedClueWord != null) {
      _collapseClue();
    }
    setState(() {
      if (_toastMessage != null) {
        ++_toastToken;
        _toastMessage = null;
      }
      _isClueMenuOpen = !_isClueMenuOpen;
    });
  }

  void _openBonusJar() {
    if (_toastMessage != null) {
      _dismissToast();
    }
    if (_expandedClueWord != null) {
      _collapseClue();
    }
    if (_isClueMenuOpen) {
      setState(() => _isClueMenuOpen = false);
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => BonusJarSheet(
        level: ref.read(gameSessionProvider(_sessionKey)).level,
      ),
    );
  }

  void _onBoardCellTap(List<CrosswordWord> cellWords) {
    final foundWords = _currentFoundWords();
    final hasUnsolved = cellWords.any((w) => !foundWords.contains(w.word));

    if (_expandedClueWord != null) {
      _collapseClue();
    }

    if (hasUnsolved) {
      if (_toastMessage != null) {
        _dismissToast();
      }
      ref
          .read(gameSessionProvider(_sessionKey).notifier)
          .toggleUnsolvedSelection(cellWords);
    } else if (cellWords.isNotEmpty) {
      final word = cellWords.first;
      final meaning = word.meta.meaning.trim();
      _showToast(
        meaning.isNotEmpty ? '${word.word}: $meaning' : '${word.word} — Valid word!',
        color: widget.level.palette.accent,
      );
    }
  }

  Future<void> _onBubbleSelectClue(ClueType type) async {
    final controller = ref.read(gameSessionProvider(_sessionKey).notifier);
    final target = controller.resolveTargetWord(preferredClueType: type);
    if (target == null) {
      _showToast('All words solved!', color: AppTheme.successTeal);
      return;
    }

    if (!target.meta.hasClue(type)) {
      _showToast(
        'No ${type.label.toLowerCase()} for this ${target.length}-letter word',
        color: AppTheme.inkMuted,
      );
      return;
    }

    final alreadyUnlocked = _currentUnlockedClues(target.word).contains(type);

    if (alreadyUnlocked) {
      // Single source of truth: highlight the word and expand its overlay pill.
      _expandClueByWord(target.word);
      return;
    }

    final ok = await controller.unlockSemanticClue(
      word: target.word,
      clueType: type,
    );
    if (!mounted) return;
    if (ok) {
      // Clue appears directly in the clue ribbon pill (no duplicate toast box).
      setState(() {
        if (_toastMessage != null) {
          ++_toastToken;
          _toastMessage = null;
        }
        _expandedClueWord = null;
        _expandedClueAnchor = null;
      });
    } else {
      _showToast(
        'Need ${type.cost} coins for ${type.label}',
        color: AppTheme.errorCoral,
      );
    }
  }

  Future<void> _onBubbleRevealLetter() async {
    final controller = ref.read(gameSessionProvider(_sessionKey).notifier);
    final target = controller.resolveTargetWord();
    if (target == null) {
      return;
    }

    final res = await controller.revealLetter(target.word);
    if (!mounted) return;

    if (!res.success) {
      _showToast(res.message, color: AppTheme.errorCoral);
      return;
    }

    // No written toast feedback for revealing a letter — the tile animation +
    // dingle sound hook already show what happened.
    if (res.levelJustCompleted) {
      await Future<void>.delayed(const Duration(milliseconds: 420));
      if (mounted) {
        _showCompleteDialog(res.rewardEarned);
      }
    }
  }

  Future<void> _onWordSubmitted(String word) async {
    final controller = ref.read(gameSessionProvider(_sessionKey).notifier);
    final result = await controller.submitWord(word);
    if (!mounted) return;

    switch (result.kind) {
      case SubmitFeedbackKind.foundTarget:
        _showToast(
          result.message.contains('fits')
              ? result.message
              : '${result.word} — Nice!',
          color: AppTheme.successTeal,
        );
        break;
      case SubmitFeedbackKind.foundBonus:
        _showToast(
          result.message.isNotEmpty
              ? '${result.word} — ${result.message}'
              : '${result.word} saved to Bonus Jar!',
          color: AppTheme.coinGoldDark,
        );
        break;
      case SubmitFeedbackKind.alreadyFound:
        _showToast(result.message, color: AppTheme.inkDark);
        break;
      case SubmitFeedbackKind.invalid:
        _showToast(result.message, color: AppTheme.errorCoral);
        break;
      case SubmitFeedbackKind.none:
        break;
    }

    if (result.levelJustCompleted) {
      await Future<void>.delayed(const Duration(milliseconds: 480));
      if (!mounted) return;
      _showCompleteDialog(result.rewardEarned);
    }
  }

  void _showCompleteDialog(int rewardEarned) {
    final content = ref.read(gameContentProvider).value;
    final progress = ref.read(progressProvider);
    final activeLevel = ref.read(gameSessionProvider(_sessionKey)).level;
    final isDictPractice = activeLevel.id.startsWith('dict_');
    LevelModel? nextLevel;
    if (isDictPractice && content != null) {
      nextLevel = CrosswordGenerator.generateFromCandidates(
        candidateSeeds: progress.learnedWords.toList(),
        dictionary: content.buildFullDictionary(),
        idPrefix: 'dict',
        title: 'Dictionary Practice',
        wonderId: 'dictionary_practice',
        wonderTitle: 'Dictionary Practice',
        palette: activeLevel.palette,
        avoidSeeds: progress.recentReplayLevelIds
            .where((id) => id.startsWith('dict_'))
            .map((id) => id.replaceFirst('dict_', ''))
            .toList(),
      );
    } else if (widget.isPractice && content != null) {
      nextLevel = pickRandomCompletedLevel(content, progress);
    } else if (content != null && !activeLevel.isDaily) {
      nextLevel = content.level(activeLevel.number + 1);
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => LevelCompleteDialog(
        level: activeLevel,
        rewardEarned: rewardEarned,
        hasNextLevel: nextLevel != null,
        isPractice: widget.isPractice,
        onNextLevel: () async {
          Navigator.of(ctx).pop();
          final targetNext = nextLevel;
          if (targetNext == null) return;
          if (widget.isPractice) {
            await ref
                .read(progressProvider.notifier)
                .recordRecentReplay(targetNext.id);
            if (targetNext.id == widget.level.id) {
              ref.invalidate(gameSessionProvider(_sessionKey));
            }
          }
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => GameScreen(
                level: targetNext,
                isPractice: widget.isPractice,
              ),
            ),
          );
        },
        onGoHome: () {
          Navigator.of(ctx).pop();
          if (widget.isPractice) {
            Navigator.of(context).pop();
          } else {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionProvider(_sessionKey));
    final controller = ref.read(gameSessionProvider(_sessionKey).notifier);
    final progress = ref.watch(progressProvider);
    final activeLevel = session.level;
    final foundWords = widget.isPractice
        ? session.practiceFoundWords
        : progress.foundWordsFor(activeLevel.id);
    final revealedCells = widget.isPractice
        ? session.practiceRevealedCells
        : progress.revealedCellsFor(activeLevel.id);

    final unlockedCluesByWord = <String, Set<ClueType>>{
      for (final w in activeLevel.words)
        w.word: widget.isPractice
            ? (session.practiceUnlockedClues[w.word] ?? const {})
            : progress.unlockedCluesFor(activeLevel.id, w.word),
    };

    // Determine currently selected unsolved word (null if none selected).
    CrosswordWord? selectedUnsolved;
    if (session.selectedWordForClue != null &&
        !foundWords.contains(session.selectedWordForClue)) {
      for (final w in activeLevel.words) {
        if (w.word == session.selectedWordForClue) {
          selectedUnsolved = w;
          break;
        }
      }
    }

    final bubbleRevealCost = GameConstants.letterRevealCost(
      selectedUnsolved != null
          ? (widget.isPractice
              ? (session.practiceRevealCounts[selectedUnsolved.word] ?? 0)
              : progress.letterRevealCountFor(
                  activeLevel.id,
                  selectedUnsolved.word,
                ))
          : 0,
    );

    // Show currently unlocked clues for any unsolved word in a compact ribbon.
    final activeClues = <_ClueRibbonItem>[];
    for (final w in activeLevel.words) {
      if (foundWords.contains(w.word)) continue;
      final unlocked = unlockedCluesByWord[w.word] ?? const {};
      if (unlocked.isEmpty) continue;

      final entries = <(ClueType, String)>[];
      for (final t in ClueType.values) {
        if (unlocked.contains(t)) {
          final txt = w.meta.clueText(t);
          if (txt != null && txt.isNotEmpty) {
            entries.add((t, txt));
          }
        }
      }
      if (entries.isEmpty) continue;

      activeClues.add(
        _ClueRibbonItem(
          word: w.word,
          length: w.length,
          entries: entries,
        ),
      );
    }

    _ClueRibbonItem? expandedItem;
    if (_expandedClueWord != null) {
      for (final item in activeClues) {
        if (item.word == _expandedClueWord) {
          expandedItem = item;
          break;
        }
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayForBackground(
        topColor: widget.level.palette.bgTop,
        bottomColor: widget.level.palette.bgBottom,
      ),
      child: Scaffold(
        body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handleScreenPointerDown,
        onPointerMove: _handleScreenPointerMove,
        onPointerUp: _handleScreenPointerEnd,
        onPointerCancel: _handleScreenPointerEnd,
        child: Stack(
          key: _stackKey,
          children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _handleBackgroundTap,
            child: WonderBackdrop(
              palette: widget.level.palette,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  child: Column(
                    children: [
                      // Top bar
                      Row(
                        children: [
                          Material(
                            color: Colors.white.withValues(alpha: 0.90),
                            shape: const CircleBorder(),
                            child: IconButton(
                              icon: const Icon(Icons.arrow_back_rounded,
                                  color: AppTheme.inkDark),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.level.isDaily
                                      ? 'Daily Puzzle'
                                      : widget.level.title,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.inkDark,
                                  ),
                                ),
                                Text(
                                  widget.level.id.startsWith('dict_')
                                      ? 'Dictionary Practice'
                                      : (widget.isPractice
                                          ? 'Practice Replay • ${widget.level.wonderTitle}'
                                          : (widget.level.isDaily
                                              ? widget.level.title
                                              : widget.level.wonderTitle)),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: widget.level.palette.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CoinPill(coins: progress.coins, compact: true),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Crossword board
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: CrosswordBoard(
                            level: activeLevel,
                            foundWords: foundWords,
                            revealedCells: revealedCells,
                            unlockedCluesByWord: unlockedCluesByWord,
                            lastWordFound: session.lastWordFound,
                            highlightedWord: selectedUnsolved?.word,
                            onTapWords: _onBoardCellTap,
                          ),
                        ),
                      ),

                      // Unlocked semantic clue ribbon (fixed height — expands as centered overlay)
                      if (activeClues.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final maxChipWidth = constraints.maxWidth * 0.86;
                              return NotificationListener<ScrollStartNotification>(
                                onNotification: (_) {
                                  if (!_isAutoScrollingRibbon &&
                                      _expandedClueWord != null) {
                                    _collapseClue();
                                  }
                                  return false;
                                },
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < activeClues.length; i++) ...[
                                        if (i > 0) const SizedBox(width: 8),
                                        _CluePillCompact(
                                          key: _cluePillKeys.putIfAbsent(
                                            activeClues[i].word,
                                            GlobalKey.new,
                                          ),
                                          item: activeClues[i],
                                          maxWidth: maxChipWidth,
                                          accentColor: widget.level.palette.accent,
                                          isActive:
                                              _expandedClueWord == activeClues[i].word,
                                          onTap: () {
                                            final word = activeClues[i].word;
                                            controller.selectWordForClue(word);
                                            _toggleCluePill(word);
                                          },
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                      // Active word preview OR compact toast feedback pill
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 44,
                          maxHeight: 160,
                        ),
                        child: Center(
                          heightFactor: 1.0,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            child: session.activeWord.isNotEmpty
                                ? Container(
                                    key: const ValueKey('active_word'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: widget.level.palette.primary,
                                      borderRadius: BorderRadius.circular(24),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.16),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      session.activeWord,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: 3,
                                      ),
                                    ),
                                  )
                                : (_toastMessage != null
                                    ? GestureDetector(
                                        key: ValueKey('toast_$_toastToken'),
                                        onTap: _dismissToast,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.96),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.10),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: SingleChildScrollView(
                                            child: Text(
                                              _toastMessage!,
                                              textAlign: TextAlign.center,
                                              softWrap: true,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: _toastColor,
                                                height: 1.35,
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink()),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Bottom gameplay cluster: Bonus Jar | Wheel | Clues bubble trigger
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _SideActionButton(
                            icon: Icons.auto_awesome_rounded,
                            label:
                                '${progress.bonusJarCount}/${GameConstants.bonusJarThreshold}',
                            badgeHighlight: progress.canCollectBonusJar,
                            color: widget.level.palette.accent,
                            onTap: _openBonusJar,
                          ),
                          LetterWheel(
                            letters: session.wheelLetters,
                            palette: widget.level.palette,
                            shuffleNonce: session.shuffleNonce,
                            onWordChanged: controller.updateActiveWord,
                            onWordSubmitted: _onWordSubmitted,
                            onLetterTick: () => ref
                                .read(hapticsServiceProvider)
                                .letterTick(enabled: progress.hapticsEnabled),
                            onShuffle: controller.shuffleLetters,
                          ),
                          _SideActionButton(
                            icon: Icons.lightbulb_rounded,
                            label: 'Clues',
                            badgeHighlight: selectedUnsolved != null,
                            color: widget.level.palette.accent,
                            onTap: _toggleClueMenu,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Centered floating clue overlay (expands evenly up & down with smooth animation)
          if (expandedItem != null && _expandedClueAnchor != null)
            _ExpandedClueOverlay(
              key: ValueKey('clue_overlay_${expandedItem.word}'),
              item: expandedItem,
              anchor: _expandedClueAnchor!,
              accentColor: widget.level.palette.accent,
              isClosing: _isClosingClueOverlay,
              onCardPointerDown: () => _pointerStartedOnOverlay = true,
              onRequestClose: _collapseClue,
              onClosed: _finishCollapseClue,
            ),

          // Speed-dial floating bubble menu overlay
          if (_isClueMenuOpen)
            ClueBubbleMenu(
              targetWord: selectedUnsolved,
              unlockedClues: selectedUnsolved != null
                  ? (unlockedCluesByWord[selectedUnsolved.word] ?? const {})
                  : const {},
              revealCost: bubbleRevealCost,
              coins: progress.coins,
              onSelectClue: _onBubbleSelectClue,
              onRevealLetter: _onBubbleRevealLetter,
              onClose: () {
                if (mounted) {
                  setState(() => _isClueMenuOpen = false);
                }
              },
            ),
        ],
      ),
      ),
      ),
    );
  }
}

class _ClueRibbonItem {
  const _ClueRibbonItem({
    required this.word,
    required this.length,
    required this.entries,
  });

  final String word;
  final int length;
  final List<(ClueType, String)> entries;
}

Color _clueTypeColor(ClueType type) {
  switch (type) {
    case ClueType.meaning:
      return const Color(0xFF1E6F9F); // Ocean blue
    case ClueType.synonym:
      return AppTheme.successTeal; // Teal
    case ClueType.antonym:
      return AppTheme.errorCoral; // Coral
    case ClueType.example:
      return AppTheme.coinGoldDark; // Warm amber
  }
}

class _CluePillCompact extends StatelessWidget {
  const _CluePillCompact({
    super.key,
    required this.item,
    required this.maxWidth,
    required this.accentColor,
    required this.isActive,
    required this.onTap,
  });

  final _ClueRibbonItem item;
  final double maxWidth;
  final Color accentColor;
  final bool isActive;
  final VoidCallback onTap;

  static const double _collapsedHeight = 52.0;
  static const double _horizontalPadding = 12.0;
  static const TextStyle _bodyStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: AppTheme.inkDark,
    height: 1.30,
  );

  /// Fits prefix + optional inline "... more" strictly within 2 lines so all
  /// collapsed pills stay the exact same height.
  InlineSpan _buildCollapsedSpan(
    double availableWidth,
    TextDirection dir,
    TextScaler scaler,
  ) {
    final first = item.entries.first;
    final firstType = first.$1;
    final firstText = first.$2;
    final prefix = '${item.length}L ${firstType.shortLabel}: ';
    final prefixColor = _clueTypeColor(firstType);
    final hasExtra = item.entries.length > 1;

    bool fits(TextSpan span) {
      final p = TextPainter(
        text: span,
        maxLines: 2,
        textDirection: dir,
        textScaler: scaler,
      )..layout(maxWidth: availableWidth);
      return !p.didExceedMaxLines;
    }

    TextSpan makeSpan(String body, {required bool withMore}) {
      return TextSpan(
        style: _bodyStyle,
        children: [
          TextSpan(
            text: '${item.length}L ',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          TextSpan(
            text: '${firstType.shortLabel}: ',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: prefixColor,
            ),
          ),
          TextSpan(text: body),
          if (withMore) ...[
            const TextSpan(text: '... '),
            TextSpan(
              text: 'more',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
          ],
        ],
      );
    }

    final plain = makeSpan(firstText, withMore: false);
    if (!hasExtra && fits(plain)) {
      return plain;
    }

    final withAllAndMore = makeSpan(firstText, withMore: true);
    if (fits(withAllAndMore)) {
      return withAllAndMore;
    }

    var low = 0;
    var high = firstText.length;
    var best = 0;
    while (low <= high) {
      final mid = (low + high) ~/ 2;
      final candidate = firstText.substring(0, mid).trimRight();
      if (fits(makeSpan(candidate, withMore: true))) {
        best = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    var cut = firstText.substring(0, best).trimRight();
    if (best < firstText.length) {
      final lastSpace = cut.lastIndexOf(' ');
      if (lastSpace > prefix.length ~/ 2) {
        cut = cut.substring(0, lastSpace).trimRight();
      }
    }
    cut = cut.replaceAll(RegExp(r'[.,;:]+$'), '');
    return makeSpan(cut, withMore: true);
  }

  @override
  Widget build(BuildContext context) {
    final innerWidth =
        (maxWidth - _horizontalPadding * 2).clamp(80.0, maxWidth);
    final dir = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);

    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: isActive ? 0.35 : 1.0,
        child: Container(
          height: _collapsedHeight,
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: const EdgeInsets.symmetric(
            horizontal: _horizontalPadding,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1.0,
            child: Text.rich(
              _buildCollapsedSpan(innerWidth, dir, scaler),
              maxLines: 2,
              softWrap: true,
              overflow: TextOverflow.clip,
            ),
          ),
        ),
      ),
    );
  }
}

/// Overlay card centered vertically over its anchor pill so it expands evenly
/// upwards and downwards with a smooth open/close animation and zero layout shift.
class _ExpandedClueOverlay extends StatefulWidget {
  const _ExpandedClueOverlay({
    super.key,
    required this.item,
    required this.anchor,
    required this.accentColor,
    required this.isClosing,
    required this.onCardPointerDown,
    required this.onRequestClose,
    required this.onClosed,
  });

  final _ClueRibbonItem item;
  final Rect anchor;
  final Color accentColor;
  final bool isClosing;
  final VoidCallback onCardPointerDown;
  final VoidCallback onRequestClose;
  final VoidCallback onClosed;

  @override
  State<_ExpandedClueOverlay> createState() => _ExpandedClueOverlayState();
}

class _ExpandedClueOverlayState extends State<_ExpandedClueOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 210),
    );
    _scaleAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ).drive(Tween<double>(begin: 0.55, end: 1.0));
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant _ExpandedClueOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isClosing && !oldWidget.isClosing) {
      _controller.reverse().whenComplete(() {
        if (mounted && widget.isClosing) {
          widget.onClosed();
        }
      });
    } else if (!widget.isClosing && oldWidget.isClosing) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final topBound = media.padding.top + 12.0;
    final bottomBound = media.padding.bottom + 12.0;

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stackH = constraints.maxHeight;
          final availableH = (stackH - topBound - bottomBound).clamp(80.0, stackH);

          // Lock strictly to the anchor pill's exact X position & width so
          // expansion happens ONLY vertically without covering neighbors.
          final overlayWidth = widget.anchor.width;
          final left = widget.anchor.left;

          final desiredCenterY =
              (widget.anchor.center.dy - topBound).clamp(0.0, availableH);
          final alignY = ((desiredCenterY / availableH) * 2.0 - 1.0)
              .clamp(-1.0, 1.0);

          return Stack(
            children: [
              // Transparent scrim — tapping anywhere outside collapses smoothly.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.onRequestClose,
                ),
              ),
              Positioned(
                left: left,
                width: overlayWidth,
                top: topBound,
                bottom: bottomBound,
                child: Align(
                  alignment: Alignment(0, alignY),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _fadeAnim.value,
                        child: Transform.scale(
                          scaleX: 1.0,
                          scaleY: _scaleAnim.value,
                          alignment: Alignment.center,
                          child: child,
                        ),
                      );
                    },
                    child: Listener(
                      onPointerDown: (_) => widget.onCardPointerDown(),
                      child: GestureDetector(
                        onTap: widget.onRequestClose,
                        onDoubleTap: widget.onRequestClose,
                        child: Container(
                          width: overlayWidth,
                          constraints: BoxConstraints(
                            minHeight: widget.anchor.height,
                            maxHeight: 240,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.98),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: widget.accentColor.withValues(alpha: 0.50),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    '${widget.item.length}-letter word',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                      color: AppTheme.inkMuted,
                                    ),
                                  ),
                                ),
                                for (var i = 0;
                                    i < widget.item.entries.length;
                                    i++) ...[
                                  if (i > 0) const SizedBox(height: 6),
                                  _ColorCodedClueRow(
                                    type: widget.item.entries[i].$1,
                                    text: widget.item.entries[i].$2,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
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
}

class _ColorCodedClueRow extends StatelessWidget {
  const _ColorCodedClueRow({
    required this.type,
    required this.text,
  });

  final ClueType type;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = _clueTypeColor(type);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          margin: const EdgeInsets.only(top: 1, right: 8),
          padding: const EdgeInsets.symmetric(vertical: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Text(
            type.shortLabel,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: 0.3,
            ),
          ),
        ),
        Expanded(
          child: Text(
            text,
            softWrap: true,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkDark,
              fontStyle:
                  type == ClueType.example ? FontStyle.italic : FontStyle.normal,
              height: 1.32,
            ),
          ),
        ),
      ],
    );
  }
}

class _SideActionButton extends StatelessWidget {
  const _SideActionButton({
    required this.icon,
    required this.label,
    required this.badgeHighlight,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool badgeHighlight;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: badgeHighlight
                  ? AppTheme.coinGold
                  : Colors.white.withValues(alpha: 0.92),
              shape: const CircleBorder(),
              elevation: 0,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox(
                  width: 54,
                  height: 54,
                  child: Icon(
                    icon,
                    color: badgeHighlight ? AppTheme.inkDark : color,
                    size: 26,
                  ),
                ),
              ),
            ),
            if (badgeHighlight)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppTheme.errorCoral,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
        ),
      ],
    );
  }
}
