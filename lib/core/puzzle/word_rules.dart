import 'package:wow_clone/data/models/word_entry.dart';

/// Returns a 26-bit mask representing which ASCII letters A–Z appear in [text].
/// Lets generators reject ~99% of words in a single bitwise check:
/// `(wordMask & ~wheelMask) == 0`.
int letterBitmask(String text) {
  var mask = 0;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    final upper = (code >= 97 && code <= 122) ? code - 32 : code;
    if (upper >= 65 && upper <= 90) {
      mask |= 1 << (upper - 65);
    }
  }
  return mask;
}

/// Shared pure-Dart word validation helpers used by both [CrosswordGenerator]
/// and [SubstitutionResolver].
bool canFormWord(String word, List<String> letters) {
  final counts = <String, int>{};
  for (final l in letters) {
    final upper = l.toUpperCase();
    counts[upper] = (counts[upper] ?? 0) + 1;
  }
  for (var i = 0; i < word.length; i++) {
    final ch = word[i].toUpperCase();
    final left = counts[ch] ?? 0;
    if (left <= 0) return false;
    counts[ch] = left - 1;
  }
  return true;
}

/// Returns true when [word] looks like a simple `-s` plural or 3rd-person verb
/// whose singular/base word exists in [dictionaryWords] (e.g. `RATS -> RAT`,
/// `FORTS -> FORT`, `ACTS -> ACT`, `NOTES -> NOTE`).
/// Safe for non-plural words ending in `S` like `THIS`, `GLASS`, `GRASS`, `BUS`.
bool isSimpleSPluralOrVerb(String word, Set<String> dictionaryWords) {
  final upper = word.toUpperCase();
  if (upper.length <= 3) return false;
  if (!upper.endsWith('S') || upper.endsWith('SS')) return false;
  final base = upper.substring(0, upper.length - 1);
  return dictionaryWords.contains(base);
}

/// Stable identifier for a crossword slot regardless of word substitution.
String crosswordSlotKey(CrosswordWord w) =>
    '${w.row},${w.col},${w.direction.name}';

/// Returns true when every shared cell `(row, col)` across [words] agrees on
/// the exact same uppercase letter. Prevents corrupted boards like `TCCENT` or
/// `CARC` where two crossing words disagree at their intersection.
bool hasValidCrossings(List<CrosswordWord> words) {
  final grid = <(int, int), String>{};
  for (final w in words) {
    for (final pos in w.cells) {
      final ch = w.charAt(pos.$1, pos.$2).toUpperCase();
      final existing = grid[pos];
      if (existing != null && existing != ch) return false;
      grid[pos] = ch;
    }
  }
  return true;
}
