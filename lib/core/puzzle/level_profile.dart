import 'dart:math';

import 'package:wow_clone/core/puzzle/crossword_generator.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

/// Difficulty & pacing recipe for any level number starting from Level 1.
///
/// - **Levels 1–10**: Easy onboarding (Tier 1 everyday words, no wave peaks).
/// - **Levels 11+**: Repeating **5-level sawtooth wave** layered on top of a
///   slowly rising global baseline (`11–20` Easy+, `21–40` Medium, `41+` Challenging).
///   Level 5 is always easier than Level 15, and Level 15 is easier than Level 45.
class LevelProfile {
  const LevelProfile({
    required this.levelNumber,
    required this.tierLabel,
    required this.minWheelLetters,
    required this.maxWheelLetters,
    required this.minWords,
    required this.maxWords,
    required this.maxDifficulty,
    required this.waveStep,
    required this.isChapterPeak,
    required this.coinBonus,
  });

  final int levelNumber;
  final String tierLabel;
  final int minWheelLetters;
  final int maxWheelLetters;
  final int minWords;
  final int maxWords;
  final int maxDifficulty;

  /// `0` (breather) .. `4` (chapter peak) for levels 11+. Always `0` for 1–10.
  final int waveStep;
  final bool isChapterPeak;
  final int coinBonus;

  static LevelProfile forLevel(int levelNumber) {
    final lv = levelNumber < 1 ? 1 : levelNumber;

    // Levels 1–10: Onboarding / Easy (no wave peaks yet).
    if (lv <= 10) {
      return LevelProfile(
        levelNumber: lv,
        tierLabel: 'Easy',
        minWheelLetters: lv <= 4 ? 4 : 5,
        maxWheelLetters: lv <= 3 ? 4 : 5,
        minWords: 3,
        maxWords: lv <= 5 ? 4 : 5,
        maxDifficulty: 1,
        waveStep: 0,
        isChapterPeak: false,
        coinBonus: 0,
      );
    }

    // Levels 11+: 5-level sawtooth wave (0=breather, 1=steady, 2=steady+, 3=tricky, 4=peak)
    final waveStep = (lv - 11) % 5;
    final isPeak = waveStep == 4;
    final isTricky = waveStep == 3;
    final isBreather = waveStep == 0;

    // Bracket 1: Levels 11–20 (Easy+ / Warm-Up)
    if (lv <= 20) {
      return LevelProfile(
        levelNumber: lv,
        tierLabel: isPeak ? 'Warm-Up Peak' : 'Easy+',
        minWheelLetters: isBreather ? 5 : (isPeak ? 6 : 5),
        maxWheelLetters: isBreather ? 5 : 6,
        minWords: 3,
        maxWords: isBreather ? 5 : (isPeak ? 6 : 5),
        maxDifficulty: (isTricky || isPeak) ? 2 : 1,
        waveStep: waveStep,
        isChapterPeak: isPeak,
        coinBonus: isPeak ? 10 : 0,
      );
    }

    // Bracket 2: Levels 21–40 (Medium)
    if (lv <= 40) {
      return LevelProfile(
        levelNumber: lv,
        tierLabel: isPeak ? 'Chapter Peak' : 'Medium',
        minWheelLetters: isBreather ? 5 : 6,
        maxWheelLetters: isPeak ? 7 : 6,
        minWords: 4,
        maxWords: isBreather ? 5 : (isPeak ? 7 : 6),
        maxDifficulty: 2,
        waveStep: waveStep,
        isChapterPeak: isPeak,
        coinBonus: isPeak ? 15 : 0,
      );
    }

    // Bracket 3: Levels 41+ (Challenging / Endless)
    return LevelProfile(
      levelNumber: lv,
      tierLabel: isPeak ? 'Peak Challenge' : 'Challenging',
      minWheelLetters: isBreather ? 6 : (isPeak ? 7 : 6),
      maxWheelLetters: 7,
      minWords: isBreather ? 4 : 5,
      maxWords: isBreather ? 6 : (isPeak ? 8 : 7),
      maxDifficulty: 3,
      waveStep: waveStep,
      isChapterPeak: isPeak,
      coinBonus: isPeak ? 20 : 0,
    );
  }
}

/// Deterministically generates every campaign level (`level_1`, `level_2`, ...)
/// directly from Bucket 1 using [LevelProfile]'s curve and cycling Wonder themes.
class LevelGenerator {
  const LevelGenerator._();

  static String idForNumber(int levelNumber) => 'level_$levelNumber';

  static const int noRepeatRecentLevels = 7;
  static const int minUnusedPoolBeforeReset = 10;

  static LevelModel buildLevel({
    required int levelNumber,
    required Map<String, WordMeta> dictionary,
    Set<String> usedWords = const {},
    Set<String> recentWords = const {},
  }) {
    final lv = levelNumber < 1 ? 1 : levelNumber;
    final profile = LevelProfile.forLevel(lv);
    final theme = WonderPalette.themeForLevel(lv);
    final wonderTitle = '${theme.title} • ${profile.tierLabel}';
    final levelId = idForNumber(lv);

    // Filter Bucket 1 seeds matching this level's wheel size & difficulty.
    final eligible = <String>[];
    final fallback = <String>[];
    for (final entry in dictionary.entries) {
      final w = entry.key.toUpperCase();
      final meta = entry.value;
      if (meta.meaning.trim().isEmpty) continue;
      if (w.length < profile.minWheelLetters ||
          w.length > profile.maxWheelLetters) {
        continue;
      }
      fallback.add(w);
      if (meta.difficulty <= profile.maxDifficulty) {
        if (lv > 40 && meta.difficulty == 1 && !profile.isChapterPeak) {
          continue;
        }
        eligible.add(w);
      }
    }

    eligible.sort();
    fallback.sort();
    final pool = eligible.isNotEmpty ? eligible : fallback;

    LevelModel? tryPool(
      List<String> seeds, {
      required bool strictAvoid,
      required bool strictHardAvoid,
      required int salt,
    }) {
      if (seeds.isEmpty) return null;
      final rng = Random(lv * 7919 + salt);
      final startIdx = rng.nextInt(seeds.length);
      final tries = seeds.length < 72 ? seeds.length : 72;
      for (var i = 0; i < tries; i++) {
        final seed = seeds[(startIdx + i * 11) % seeds.length];
        final generated = CrosswordGenerator.generateFromSeed(
          seedWord: seed,
          dictionary: dictionary,
          id: levelId,
          title: 'Level $lv',
          wonderId: theme.id,
          wonderTitle: wonderTitle,
          palette: theme.palette,
          minWords: profile.minWords,
          maxWords: profile.maxWords,
          maxDifficulty: profile.maxDifficulty,
          avoidWords: usedWords,
          hardAvoidWords: recentWords,
          strictAvoid: strictAvoid,
          strictHardAvoid: strictHardAvoid,
          random: Random(lv * 1009 + salt + i),
        );
        if (generated != null && generated.words.length >= profile.minWords) {
          return LevelModel(
            id: levelId,
            number: lv,
            title: 'Level $lv',
            wonderId: theme.id,
            wonderTitle: wonderTitle,
            palette: theme.palette,
            letters: generated.letters,
            rows: generated.rows,
            cols: generated.cols,
            words: generated.words,
            bonusWords: generated.bonusWords,
          );
        }
      }
      return null;
    }

    // Pass 1: Strictly avoid ALL previously used words (until < 10 unused remain
    // in this tier's seed pool).
    final unusedPool = pool
        .where((w) => !usedWords.contains(w) && !recentWords.contains(w))
        .toList();
    if (unusedPool.length >= minUnusedPoolBeforeReset) {
      final strict = tryPool(
        unusedPool,
        strictAvoid: true,
        strictHardAvoid: true,
        salt: 137,
      );
      if (strict != null) return strict;
    }

    // Pass 2: Pool exhausted (< 10 unused) or no strict packing found — allow
    // older words, but STILL guarantee zero repeats within the last 7 levels.
    final nonRecentPool =
        pool.where((w) => !recentWords.contains(w)).toList();
    final cooled = tryPool(
      nonRecentPool,
      strictAvoid: false,
      strictHardAvoid: true,
      salt: 277,
    );
    if (cooled != null) return cooled;

    // Pass 3: Soft preference fallback so no level can ever fail to build.
    final soft = tryPool(
      pool,
      strictAvoid: false,
      strictHardAvoid: false,
      salt: 409,
    );
    if (soft != null) return soft;

    // Guaranteed fallback so no level number can ever fail to build.
    final rng = Random(lv * 7919 + 521);
    final anySeeds = dictionary.entries
        .where((e) => e.key.length >= 4 && e.value.meaning.trim().isNotEmpty)
        .map((e) => e.key)
        .toList()
      ..sort();
    final safe = CrosswordGenerator.generateFromCandidates(
      candidateSeeds: anySeeds,
      dictionary: dictionary,
      avoidSeeds: recentWords.toList(),
      idPrefix: 'level_fb_$lv',
      title: 'Level $lv',
      wonderId: theme.id,
      wonderTitle: wonderTitle,
      palette: theme.palette,
      minWords: 2,
      maxWords: profile.maxWords,
      random: rng,
    )!;

    return LevelModel(
      id: levelId,
      number: lv,
      title: 'Level $lv',
      wonderId: theme.id,
      wonderTitle: wonderTitle,
      palette: theme.palette,
      letters: safe.letters,
      rows: safe.rows,
      cols: safe.cols,
      words: safe.words,
      bonusWords: safe.bonusWords,
    );
  }
}
