import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class SubstitutionOutcome {
  const SubstitutionOutcome({
    required this.updatedLevel,
    required this.originalWord,
    required this.substitutedWord,
    required this.slotKey,
    required this.changedCrossingSlots,
  });

  final LevelModel updatedLevel;
  final String originalWord;
  final String substitutedWord;
  final String slotKey;

  /// Map of `slotKey -> replacementWord` for any crossing unsolved words that
  /// were automatically adjusted to keep the board 100% solvable.
  final Map<String, String> changedCrossingSlots;
}

/// Pure-Dart resolver deciding whether a valid bonus word (like `ROSE`) can
/// safely fill an unsolved crossword slot (like `RIDE`) without breaking any
/// solved letters, reveal hints, bought semantic clues, or crossing words.
class SubstitutionResolver {
  const SubstitutionResolver._();

  static SubstitutionOutcome? trySubstitute({
    required LevelModel level,
    required String candidateRaw,
    required Set<String> foundWords,
    required Set<String> revealedCells,
    required Map<String, Set<ClueType>> unlockedCluesByWord,
    required Map<String, WordMeta> dictionary,
    Set<String> validBonusWords = const {},
    Map<String, WordMeta> bonusWordMeta = const {},
  }) {
    final candidate = candidateRaw.trim().toUpperCase();
    if (candidate.length < GameConstants.minWordLength) return null;
    if (!canFormWord(candidate, level.letters)) return null;

    final richMeta = dictionary[candidate];
    final hasRichMeta = richMeta != null && richMeta.meaning.trim().isNotEmpty;
    final isValidBucket2 = validBonusWords.contains(candidate);
    if (!hasRichMeta && !isValidBucket2) return null;

    final meta =
        hasRichMeta ? richMeta : (bonusWordMeta[candidate] ?? WordMeta.plain(candidate));

    // Already on the board (solved or unsolved).
    if (level.wordSet.contains(candidate)) return null;

    final dictKeys = dictionary.keys.map((k) => k.toUpperCase()).toSet();

    // Avoid creating awkward base + "-s" pairs like RAT + RATS on the same board.
    // Standalone -s plurals/verbs (like HOES or TICKS) are allowed when the player
    // discovers them, even though CrosswordGenerator never intentionally generates them.
    for (final existing in level.wordSet) {
      if (existing.length == candidate.length + 1 &&
          existing == '${candidate}S' &&
          !existing.endsWith('SS')) {
        return null;
      }
      if (candidate.length == existing.length + 1 &&
          candidate == '${existing}S' &&
          !candidate.endsWith('SS')) {
        return null;
      }
    }

    // Compute fixed/visible cells (solved words + purchased Reveal Letter hints).
    final visibleCellLetters = <(int, int), String>{};
    for (final w in level.words) {
      final isFound = foundWords.contains(w.word);
      for (final pos in w.cells) {
        if (isFound ||
            revealedCells.contains(GameProgress.cellKey(pos.$1, pos.$2))) {
          visibleCellLetters[pos] = w.charAt(pos.$1, pos.$2);
        }
      }
    }

    // Try every unsolved slot of the same length with NO bought semantic clues.
    final ranked = <(int, int, SubstitutionOutcome)>[];

    for (var slotIdx = 0; slotIdx < level.words.length; slotIdx++) {
      final slot = level.words[slotIdx];
      if (foundWords.contains(slot.word)) continue;
      if (slot.length != candidate.length) continue;

      // Never swap a slot whose semantic clue was already purchased.
      final boughtClues = unlockedCluesByWord[slot.word] ?? const {};
      if (boughtClues.isNotEmpty) continue;

      // Rule: must match every visible (solved or hint-revealed) letter in slot.
      var matchesVisible = true;
      for (var i = 0; i < slot.cells.length; i++) {
        final pos = slot.cells[i];
        final fixed = visibleCellLetters[pos];
        if (fixed != null && fixed != candidate[i]) {
          matchesVisible = false;
          break;
        }
      }
      if (!matchesVisible) continue;

      // Check every crossing unsolved word to ensure the board remains solvable.
      final usedWords = <String>{
        ...level.wordSet.where((w) => w != slot.word),
        candidate,
      };
      final replacementMap = <String, String>{};
      final updatedWords = List<CrosswordWord>.from(level.words);
      updatedWords[slotIdx] = CrosswordWord(
        word: candidate,
        row: slot.row,
        col: slot.col,
        direction: slot.direction,
        meta: meta,
      );

      var crossingValid = true;
      var changedCrossings = 0;
      final slotCells = slot.cells;

      for (var i = 0; i < slotCells.length; i++) {
        final pos = slotCells[i];
        final newChar = candidate[i];
        if (newChar == slot.word[i]) continue;

        // Find any crossing word sharing this cell.
        for (var otherIdx = 0; otherIdx < level.words.length; otherIdx++) {
          if (otherIdx == slotIdx) continue;
          final other = updatedWords[otherIdx];
          final otherCells = other.cells;
          final crossOffset = otherCells.indexOf(pos);
          if (crossOffset == -1) continue;

          // A solved crossing word was already blocked by matchesVisible above.
          if (foundWords.contains(other.word)) {
            crossingValid = false;
            break;
          }

          // Don't silently mutate a crossing word with purchased semantic clues.
          if ((unlockedCluesByWord[other.word] ?? const {}).isNotEmpty) {
            crossingValid = false;
            break;
          }

          // Build the exact fixed-letter constraint for `other` across BOTH
          // visible (solved/hint-revealed) cells AND every other word currently
          // on the board (including unsolved crossing words like `ACCENT` or
          // `CARE`), so mutating `other` can never corrupt a third word.
          final requiredOtherLetters = <(int, int), String>{
            ...visibleCellLetters,
          };
          for (var wIdx = 0; wIdx < updatedWords.length; wIdx++) {
            if (wIdx == otherIdx) continue;
            final w = updatedWords[wIdx];
            for (final wPos in w.cells) {
              requiredOtherLetters[wPos] = w.charAt(wPos.$1, wPos.$2).toUpperCase();
            }
          }

          // Find a valid replacement word for the crossing slot that fits
          // the new crossing letter AND all other crossing/visible cells.
          String? foundReplacement;
          for (final wKey in dictKeys) {
            if (wKey.length != other.length) continue;
            if (usedWords.contains(wKey)) continue;
            if (wKey[crossOffset] != newChar) continue;
            if (!canFormWord(wKey, level.letters)) continue;
            if (isSimpleSPluralOrVerb(wKey, dictKeys)) continue;
            final otherMeta = dictionary[wKey];
            if (otherMeta == null || otherMeta.meaning.trim().isEmpty) continue;

            var ok = true;
            for (var k = 0; k < otherCells.length; k++) {
              if (k == crossOffset) continue;
              final required = requiredOtherLetters[otherCells[k]];
              if (required != null && required != wKey[k]) {
                ok = false;
                break;
              }
            }
            if (!ok) continue;

            foundReplacement = wKey;
            break;
          }

          if (foundReplacement == null) {
            crossingValid = false;
            break;
          }

          usedWords.remove(other.word);
          usedWords.add(foundReplacement);
          changedCrossings++;
          replacementMap[crosswordSlotKey(other)] = foundReplacement;
          updatedWords[otherIdx] = CrosswordWord(
            word: foundReplacement,
            row: other.row,
            col: other.col,
            direction: other.direction,
            meta: dictionary[foundReplacement]!,
          );
        }
        if (!crossingValid) break;
      }

      if (!crossingValid) continue;

      // Hard post-substitution integrity guard: never emit a board with any
      // conflicting intersection or unformable word.
      if (!hasValidCrossings(updatedWords)) continue;
      if (!updatedWords.every((w) => canFormWord(w.word, level.letters))) {
        continue;
      }

      final nextLevel = LevelModel(
        id: level.id,
        number: level.number,
        title: level.title,
        wonderId: level.wonderId,
        wonderTitle: level.wonderTitle,
        palette: level.palette,
        letters: level.letters,
        rows: level.rows,
        cols: level.cols,
        words: updatedWords,
        bonusWords: level.bonusWords.where((w) => w != candidate).toList(),
        isDaily: level.isDaily,
      );

      ranked.add((
        changedCrossings,
        slotIdx,
        SubstitutionOutcome(
          updatedLevel: nextLevel,
          originalWord: slot.word,
          substitutedWord: candidate,
          slotKey: crosswordSlotKey(slot),
          changedCrossingSlots: replacementMap,
        ),
      ));
    }

    if (ranked.isEmpty) return null;
    // Prefer zero changed crossing letters first, then earliest slot.
    ranked.sort((a, b) {
      final cCmp = a.$1.compareTo(b.$1);
      return cCmp != 0 ? cCmp : a.$2.compareTo(b.$2);
    });
    return ranked.first.$3;
  }
}
