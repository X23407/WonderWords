import 'dart:collection';
import 'dart:math';

import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class _Placement {
  const _Placement({
    required this.word,
    required this.row,
    required this.col,
    required this.direction,
  });

  final String word;
  final int row;
  final int col;
  final WordDirection direction;
}

class _GridCell {
  _GridCell(this.letter, this.directions);

  final String letter;
  final Set<WordDirection> directions;
}

/// Pure-Dart crossword layout generator designed to be reused for both
/// Dictionary Practice and a future Endless Procedural Mode.
///
/// Enforces:
/// - All target words formable from the seed's letter multiset
/// - No simple `-s` plural/verb targets (e.g. `RATS`, `FORTS`)
/// - Exact perpendicular crossings only
/// - Empty head/tail cells and no parallel side-by-side touching
/// - Single connected crossword graph
/// - Bounded search (`maxNodes`) so even huge dictionaries stay fast on mobile
class CrosswordGenerator {
  const CrosswordGenerator._();

  static LevelModel? generateFromSeed({
    required String seedWord,
    required Map<String, WordMeta> dictionary,
    required String id,
    required String title,
    required String wonderId,
    required String wonderTitle,
    required WonderPalette palette,
    int maxWords = 6,
    int minWords = 2,
    int maxNodes = 4000,
    int? maxDifficulty,
    Set<String> avoidWords = const {},
    Set<String> hardAvoidWords = const {},
    bool strictAvoid = false,
    bool strictHardAvoid = false,
    bool isDaily = false,
    Random? random,
  }) {
    final seed = seedWord.trim().toUpperCase();
    if (seed.length < GameConstants.minWordLength) return null;

    final letters = seed.split('');
    final wheelMask = letterBitmask(seed);
    final rng = random ?? Random();
    final dictKeys = dictionary.keys.map((k) => k.toUpperCase()).toSet();

    // Collect valid target candidates (fast bitmask pre-filter, excluding -s plurals/verbs).
    final validTargets = <String>[];
    final validBonus = <String>[];

    for (final raw in dictKeys) {
      if (raw.length < GameConstants.minWordLength || raw.length > seed.length) {
        continue;
      }
      if ((letterBitmask(raw) & ~wheelMask) != 0) continue;
      if (!canFormWord(raw, letters)) continue;
      if (raw != seed && isSimpleSPluralOrVerb(raw, dictKeys)) {
        validBonus.add(raw);
        continue;
      }
      final meta = dictionary[raw];
      if (meta != null && meta.meaning.trim().isNotEmpty) {
        if (maxDifficulty != null && raw != seed && meta.difficulty > maxDifficulty) {
          validBonus.add(raw);
          continue;
        }
        if (strictHardAvoid && hardAvoidWords.contains(raw)) {
          validBonus.add(raw);
          continue;
        }
        if (strictAvoid && avoidWords.contains(raw)) {
          validBonus.add(raw);
          continue;
        }
        validTargets.add(raw);
      }
    }

    if (validTargets.length < minWords) return null;
    if (strictAvoid && !validTargets.contains(seed)) return null;
    if (strictHardAvoid && !validTargets.contains(seed)) return null;

    // Prefer fresh words (not in avoidWords/hardAvoidWords) first, then words
    // outside the recent 7-level cooldown window, keeping `seed` as backbone.
    int freshnessRank(String w) {
      if (w == seed) return -1;
      if (!avoidWords.contains(w) && !hardAvoidWords.contains(w)) return 0;
      if (!hardAvoidWords.contains(w)) return 1;
      return 2;
    }

    validTargets.sort((a, b) {
      final fCmp = freshnessRank(a).compareTo(freshnessRank(b));
      if (fCmp != 0) return fCmp;
      final lenCmp = b.length.compareTo(a.length);
      if (lenCmp != 0) return lenCmp;
      return rng.nextInt(3) - 1;
    });

    final chosenWords = validTargets.take(maxWords).toList();
    // Try full set first, then shrink gracefully if a subset packs cleanly.
    for (var targetCount = chosenWords.length;
        targetCount >= minWords;
        targetCount--) {
      final subset = chosenWords.take(targetCount).toList();
      final solved = _solveLayout(subset, maxNodes: maxNodes);
      if (solved != null) {
        final (placements, rows, cols) = solved;
        final usedWords = placements.map((p) => p.word).toSet();
        final crosswordWords = placements
            .map(
              (p) => CrosswordWord(
                word: p.word,
                row: p.row,
                col: p.col,
                direction: p.direction,
                meta: dictionary[p.word]!,
              ),
            )
            .toList();

        // Anything valid from the wheel letters that wasn't placed becomes bonus.
        final bonusSet = <String>{
          ...validBonus,
          ...validTargets.where((w) => !usedWords.contains(w)),
        };

        final shuffledLetters = List<String>.from(letters)..shuffle(rng);

        return LevelModel(
          id: id,
          number: 0,
          title: title,
          wonderId: wonderId,
          wonderTitle: wonderTitle,
          palette: palette,
          letters: shuffledLetters,
          rows: rows,
          cols: cols,
          words: crosswordWords,
          bonusWords: bonusSet.toList()..sort(),
          isDaily: isDaily,
        );
      }
    }

    return null;
  }

  /// Picks a viable seed word from [candidateSeeds] and generates a puzzle.
  /// Built for both Dictionary Practice and future Endless Mode.
  static LevelModel? generateFromCandidates({
    required List<String> candidateSeeds,
    required Map<String, WordMeta> dictionary,
    required String idPrefix,
    required String title,
    required String wonderId,
    required String wonderTitle,
    required WonderPalette palette,
    List<String> avoidSeeds = const [],
    int maxWords = 6,
    int minWords = 2,
    Random? random,
  }) {
    if (candidateSeeds.isEmpty) return null;
    final rng = random ?? Random();
    final unique = candidateSeeds
        .map((w) => w.trim().toUpperCase())
        .where((w) => w.length >= 4)
        .toSet()
        .toList();
    if (unique.isEmpty) return null;

    // Prefer seeds outside avoidSeeds, and prefer longer (5+) words for richer boards.
    final fresh = unique.where((w) => !avoidSeeds.contains(w)).toList();
    final pool = fresh.isNotEmpty ? fresh : unique;
    final longer = pool.where((w) => w.length >= 5).toList();
    final ordered = <String>[
      ...(List<String>.from(longer)..shuffle(rng)),
      ...(List<String>.from(pool.where((w) => w.length < 5))..shuffle(rng)),
    ];

    for (final seed in ordered) {
      final level = generateFromSeed(
        seedWord: seed,
        dictionary: dictionary,
        id: '${idPrefix}_$seed',
        title: title,
        wonderId: wonderId,
        wonderTitle: wonderTitle,
        palette: palette,
        maxWords: maxWords,
        minWords: minWords,
        random: rng,
      );
      if (level != null) return level;
    }

    return null;
  }

  static (List<_Placement>, int, int)? _solveLayout(
    List<String> words, {
    required int maxNodes,
  }) {
    final ordered = List<String>.from(words)
      ..sort((a, b) {
        final cmp = b.length.compareTo(a.length);
        return cmp != 0 ? cmp : a.compareTo(b);
      });

    (List<_Placement>, int, int)? best;
    var bestScore = double.negativeInfinity;
    var visitedNodes = 0;

    bool isConnected(List<_Placement> placements) {
      if (placements.length <= 1) return true;
      final cellToWords = <(int, int), List<int>>{};
      for (var idx = 0; idx < placements.length; idx++) {
        final p = placements[idx];
        final dr = p.direction == WordDirection.vertical ? 1 : 0;
        final dc = p.direction == WordDirection.horizontal ? 1 : 0;
        for (var i = 0; i < p.word.length; i++) {
          cellToWords
              .putIfAbsent((p.row + dr * i, p.col + dc * i), () => <int>[])
              .add(idx);
        }
      }
      final adj = List.generate(placements.length, (_) => <int>{});
      for (final list in cellToWords.values) {
        if (list.length > 1) {
          for (final a in list) {
            for (final b in list) {
              if (a != b) adj[a].add(b);
            }
          }
        }
      }
      final seen = <int>{0};
      final queue = Queue<int>()..add(0);
      while (queue.isNotEmpty) {
        final cur = queue.removeFirst();
        for (final nxt in adj[cur]) {
          if (seen.add(nxt)) queue.add(nxt);
        }
      }
      return seen.length == placements.length;
    }

    int? checkPlacement(
      String word,
      int r,
      int c,
      WordDirection d,
      Map<(int, int), _GridCell> grid,
    ) {
      final dr = d == WordDirection.vertical ? 1 : 0;
      final dc = d == WordDirection.horizontal ? 1 : 0;
      final pr = d == WordDirection.horizontal ? 1 : 0;
      final pc = d == WordDirection.vertical ? 1 : 0;

      // Head and tail must be empty.
      if (grid.containsKey((r - dr, c - dc))) return null;
      if (grid.containsKey((r + dr * word.length, c + dc * word.length))) {
        return null;
      }

      var crossings = 0;
      for (var i = 0; i < word.length; i++) {
        final nr = r + dr * i;
        final nc = c + dc * i;
        final existing = grid[(nr, nc)];
        if (existing != null) {
          if (existing.letter != word[i] || existing.directions.contains(d)) {
            return null;
          }
          crossings++;
        } else {
          if (grid.containsKey((nr - pr, nc - pc)) ||
              grid.containsKey((nr + pr, nc + pc))) {
            return null;
          }
        }
      }
      return crossings;
    }

    List<(int, int, bool)> addWord(
      String word,
      int r,
      int c,
      WordDirection d,
      Map<(int, int), _GridCell> grid,
    ) {
      final dr = d == WordDirection.vertical ? 1 : 0;
      final dc = d == WordDirection.horizontal ? 1 : 0;
      final added = <(int, int, bool)>[];
      for (var i = 0; i < word.length; i++) {
        final pos = (r + dr * i, c + dc * i);
        final existing = grid[pos];
        if (existing != null) {
          existing.directions.add(d);
          added.add((pos.$1, pos.$2, false));
        } else {
          grid[pos] = _GridCell(word[i], {d});
          added.add((pos.$1, pos.$2, true));
        }
      }
      return added;
    }

    void removeWord(
      List<(int, int, bool)> added,
      WordDirection d,
      Map<(int, int), _GridCell> grid,
    ) {
      for (final item in added) {
        final pos = (item.$1, item.$2);
        if (item.$3) {
          grid.remove(pos);
        } else {
          grid[pos]?.directions.remove(d);
        }
      }
    }

    (List<_Placement>, int, int) normalize(List<_Placement> placements) {
      var minR = placements.first.row;
      var minC = placements.first.col;
      for (final p in placements) {
        if (p.row < minR) minR = p.row;
        if (p.col < minC) minC = p.col;
      }
      final norm = placements
          .map(
            (p) => _Placement(
              word: p.word,
              row: p.row - minR,
              col: p.col - minC,
              direction: p.direction,
            ),
          )
          .toList();
      var maxR = 0;
      var maxC = 0;
      for (final p in norm) {
        final endR = p.row + (p.direction == WordDirection.vertical ? p.word.length - 1 : 0);
        final endC = p.col + (p.direction == WordDirection.horizontal ? p.word.length - 1 : 0);
        if (endR > maxR) maxR = endR;
        if (endC > maxC) maxC = endC;
      }
      return (norm, maxR + 1, maxC + 1);
    }

    double score(int rows, int cols, int crossings) {
      final area = rows * cols;
      var aspectPenalty = (rows - cols).abs() * 2.5;
      if (cols >= rows && cols - rows <= 3) {
        aspectPenalty *= 0.4;
      }
      return crossings * 18.0 - area - aspectPenalty;
    }

    void backtrack(
      int idx,
      List<_Placement> placements,
      Map<(int, int), _GridCell> grid,
      int totalCrossings,
    ) {
      if (++visitedNodes > maxNodes) return;

      if (idx == ordered.length) {
        if (isConnected(placements)) {
          final (norm, rows, cols) = normalize(placements);
          final sc = score(rows, cols, totalCrossings);
          if (sc > bestScore) {
            bestScore = sc;
            best = (norm, rows, cols);
          }
        }
        return;
      }

      final word = ordered[idx];
      final candidates = <(int, int, int, WordDirection)>[];
      final seen = <(int, int, WordDirection)>{};

      for (final entry in grid.entries) {
        final gr = entry.key.$1;
        final gc = entry.key.$2;
        final cell = entry.value;
        for (var i = 0; i < word.length; i++) {
          if (word[i] != cell.letter) continue;
          for (final d in WordDirection.values) {
            if (cell.directions.contains(d)) continue;
            final dr = d == WordDirection.vertical ? 1 : 0;
            final dc = d == WordDirection.horizontal ? 1 : 0;
            final sr = gr - dr * i;
            final sc = gc - dc * i;
            if (!seen.add((sr, sc, d))) continue;
            final cr = checkPlacement(word, sr, sc, d, grid);
            if (cr != null && cr > 0) {
              candidates.add((cr, sr, sc, d));
            }
          }
        }
      }

      candidates.sort((a, b) => b.$1.compareTo(a.$1));
      final limit = candidates.length > 10 ? 10 : candidates.length;
      for (var i = 0; i < limit; i++) {
        final cand = candidates[i];
        final added = addWord(word, cand.$2, cand.$3, cand.$4, grid);
        placements.add(
          _Placement(
            word: word,
            row: cand.$2,
            col: cand.$3,
            direction: cand.$4,
          ),
        );
        backtrack(idx + 1, placements, grid, totalCrossings + cand.$1);
        placements.removeLast();
        removeWord(added, cand.$4, grid);
        if (visitedNodes > maxNodes) return;
      }
    }

    for (final startDir in WordDirection.values) {
      if (visitedNodes > maxNodes) break;
      final grid = <(int, int), _GridCell>{};
      final first = ordered.first;
      final added = addWord(first, 0, 0, startDir, grid);
      backtrack(
        1,
        [_Placement(word: first, row: 0, col: 0, direction: startDir)],
        grid,
        0,
      );
      removeWord(added, startDir, grid);
    }

    return best;
  }
}
