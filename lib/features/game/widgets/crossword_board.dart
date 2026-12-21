import 'dart:math';

import 'package:flutter/material.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/app_theme.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class CrosswordBoard extends StatelessWidget {
  const CrosswordBoard({
    super.key,
    required this.level,
    required this.foundWords,
    required this.revealedCells,
    required this.unlockedCluesByWord,
    required this.lastWordFound,
    required this.highlightedWord,
    required this.onTapWords,
  });

  final LevelModel level;
  final Set<String> foundWords;
  final Set<String> revealedCells;
  final Map<String, Set<ClueType>> unlockedCluesByWord;
  final String? lastWordFound;
  final String? highlightedWord;
  final ValueChanged<List<CrosswordWord>> onTapWords;

  @override
  Widget build(BuildContext context) {
    // Map each grid cell to its letter and all words covering it.
    final cellChar = <(int, int), String>{};
    final cellWords = <(int, int), List<CrosswordWord>>{};

    for (final w in level.words) {
      for (final pos in w.cells) {
        cellChar[pos] = w.charAt(pos.$1, pos.$2);
        cellWords.putIfAbsent(pos, () => <CrosswordWord>[]).add(w);
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 5.0;
        final maxTileW =
            (constraints.maxWidth - gap * (level.cols - 1)) / level.cols;
        final maxTileH =
            (constraints.maxHeight - gap * (level.rows - 1)) / level.rows;
        final tileSize = min(maxTileW, maxTileH).clamp(28.0, 56.0);

        final boardW = level.cols * tileSize + (level.cols - 1) * gap;
        final boardH = level.rows * tileSize + (level.rows - 1) * gap;

        return Center(
          child: SizedBox(
            width: boardW,
            height: boardH,
            child: Stack(
              children: [
                for (var r = 0; r < level.rows; r++)
                  for (var c = 0; c < level.cols; c++)
                    if (cellChar.containsKey((r, c)))
                      Positioned(
                        left: c * (tileSize + gap),
                        top: r * (tileSize + gap),
                        width: tileSize,
                        height: tileSize,
                        child: _buildTile(
                          row: r,
                          col: c,
                          letter: cellChar[(r, c)]!,
                          words: cellWords[(r, c)]!,
                          tileSize: tileSize,
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTile({
    required int row,
    required int col,
    required String letter,
    required List<CrosswordWord> words,
    required double tileSize,
  }) {
    final solved = words.any((w) => foundWords.contains(w.word));
    final hintRevealed = !solved && revealedCells.contains(GameProgress.cellKey(row, col));
    final visible = solved || hintRevealed;
    final isJustFound =
        solved && lastWordFound != null && words.any((w) => w.word == lastWordFound);
    final isHighlighted =
        highlightedWord != null && words.any((w) => w.word == highlightedWord);
    final hasClueDot = !visible &&
        words.any(
          (w) => (unlockedCluesByWord[w.word]?.isNotEmpty ?? false),
        );

    final bgColor = solved
        ? (isJustFound ? AppTheme.coinGold : level.palette.primary)
        : (hintRevealed
            ? const Color(0xFFFFF4D6)
            : (isHighlighted
                ? Colors.white
                : Colors.white.withValues(alpha: 0.86)));

    final borderColor = solved
        ? (isJustFound
            ? AppTheme.coinGoldDark
            : level.palette.accent.withValues(alpha: 0.35))
        : (hintRevealed
            ? AppTheme.coinGoldDark.withValues(alpha: 0.65)
            : (isHighlighted
                ? AppTheme.coinGold
                : Colors.white.withValues(alpha: 0.95)));

    final letterColor = solved
        ? (isJustFound ? AppTheme.inkDark : Colors.white)
        : level.palette.accent;

    return GestureDetector(
      onTap: () => onTapWords(words),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(tileSize * 0.22),
          border: Border.all(
            color: borderColor,
            width: isHighlighted ? 2.6 : (hintRevealed ? 2.0 : 1.2),
          ),
          boxShadow: [
            BoxShadow(
              color: isHighlighted
                  ? AppTheme.coinGold.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: visible ? 0.18 : 0.10),
              blurRadius: isHighlighted ? 8 : (visible ? 6 : 3),
              offset: const Offset(0, 2.5),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 260),
              scale: visible ? 1.0 : 0.4,
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: visible ? 1.0 : 0.0,
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: tileSize * 0.52,
                    fontWeight: FontWeight.w900,
                    color: letterColor,
                    height: 1.0,
                  ),
                ),
              ),
            ),
            if (hasClueDot)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.coinGold,
                  ),
                ),
              ),
            if (hintRevealed)
              Positioned(
                top: 3,
                right: 3,
                child: Icon(
                  Icons.lightbulb_rounded,
                  size: (tileSize * 0.22).clamp(8.0, 12.0),
                  color: AppTheme.coinGoldDark,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
