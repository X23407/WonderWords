import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/core/services/audio_service.dart';
import 'package:wow_clone/core/services/haptics_service.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/core/utils/date_key.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/data/repositories/content_repository.dart';
import 'package:wow_clone/data/repositories/progress_repository.dart';

/// Overridden inside `main()` after SharedPreferences initializes.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => const ContentRepository(),
);

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => ProgressRepository(ref.watch(sharedPreferencesProvider)),
);

final audioServiceProvider = Provider<AudioService>(
  (ref) => const PlaceholderAudioService(),
);

final hapticsServiceProvider = Provider<HapticsService>(
  (ref) => const HapticsService(),
);

final gameContentProvider = FutureProvider<GameContent>((ref) async {
  return ref.watch(contentRepositoryProvider).loadAll();
});

/// Cached Bucket 1 dictionary of all rich words (`bucket1 + campaign + daily + bonus`).
/// Overridable in tests or future Endless Mode word-pack loaders.
final wordDictionaryProvider = Provider<Map<String, WordMeta>>((ref) {
  return ref.watch(gameContentProvider).value?.buildFullDictionary() ?? const {};
});

/// Bucket 2 set of valid English words accepted as Bonus Jar entries (and safe
/// board substitutions).
final validBonusWordsProvider = Provider<Set<String>>((ref) {
  return ref.watch(gameContentProvider).value?.validBonusWords ?? const {};
});

/// Offline rich metadata for Bucket 2 words (meaning, synonyms, antonyms, example).
final bonusWordMetaProvider = Provider<Map<String, WordMeta>>((ref) {
  return ref.watch(gameContentProvider).value?.bonusWordMeta ?? const {};
});

/// Applies any persisted slot substitutions onto [level] so leaving and
/// re-entering a campaign/daily puzzle preserves substituted words cleanly.
LevelModel applySavedSubstitutions({
  required LevelModel level,
  required Map<String, String> slotOverrides,
  required Map<String, WordMeta> dictionary,
  Set<String> validBonusWords = const {},
  Map<String, WordMeta> bonusWordMeta = const {},
}) {
  if (slotOverrides.isEmpty) return level;
  var changed = false;
  final nextWords = <CrosswordWord>[];
  final swappedInWords = <String>{};

  for (final w in level.words) {
    final key = crosswordSlotKey(w);
    final replacement = slotOverrides[key]?.toUpperCase();
    final hasReplacement = replacement != null &&
        replacement != w.word &&
        (dictionary.containsKey(replacement) ||
            validBonusWords.contains(replacement));
    if (hasReplacement) {
      nextWords.add(
        CrosswordWord(
          word: replacement,
          row: w.row,
          col: w.col,
          direction: w.direction,
          meta: dictionary[replacement] ??
              bonusWordMeta[replacement] ??
              WordMeta.plain(replacement),
        ),
      );
      swappedInWords.add(replacement);
      changed = true;
    } else {
      nextWords.add(w);
    }
  }

  if (!changed) return level;
  // Self-heal corrupted legacy saves: if any persisted override introduces a
  // crossing mismatch or unformable word, fall back to the clean level grid.
  if (!hasValidCrossings(nextWords) ||
      !nextWords.every((w) => canFormWord(w.word, level.letters))) {
    return level;
  }
  return LevelModel(
    id: level.id,
    number: level.number,
    title: level.title,
    wonderId: level.wonderId,
    wonderTitle: level.wonderTitle,
    palette: level.palette,
    letters: level.letters,
    rows: level.rows,
    cols: level.cols,
    words: nextWords,
    bonusWords:
        level.bonusWords.where((w) => !swappedInWords.contains(w)).toList(),
    isDaily: level.isDaily,
  );
}

class ProgressNotifier extends Notifier<GameProgress> {
  @override
  GameProgress build() {
    return ref.watch(progressRepositoryProvider).load();
  }

  Future<void> _update(GameProgress next) async {
    state = next;
    await ref.read(progressRepositoryProvider).save(next);
  }

  Future<void> completeOnboarding() async {
    await _update(state.copyWith(onboardingSeen: true));
  }

  Future<void> setOnboardingSeen(bool seen) async {
    await _update(state.copyWith(onboardingSeen: seen));
  }

  Future<void> toggleSound(bool enabled) async {
    await _update(state.copyWith(soundEnabled: enabled));
  }

  Future<void> toggleHaptics(bool enabled) async {
    await _update(state.copyWith(hapticsEnabled: enabled));
  }

  Future<void> setToastDurationSeconds(int seconds) async {
    final clamped = seconds.clamp(
      GameConstants.minToastSeconds,
      GameConstants.maxToastSeconds,
    );
    await _update(state.copyWith(toastDurationSeconds: clamped));
  }

  Future<void> recordTargetWord({
    required String levelId,
    required String word,
    bool addToDictionary = true,
  }) async {
    final upper = word.toUpperCase();
    final foundMap = Map<String, Set<String>>.from(
      state.foundWordsByLevel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
    foundMap.putIfAbsent(levelId, () => <String>{}).add(upper);

    final learned = addToDictionary
        ? (Set<String>.from(state.learnedWords)..add(upper))
        : state.learnedWords;

    await _update(
      state.copyWith(
        foundWordsByLevel: foundMap,
        learnedWords: learned,
      ),
    );
  }

  Future<void> recordBonusWord({
    required String levelId,
    required String word,
    bool addToDictionary = true,
  }) async {
    final upper = word.toUpperCase();
    final bonusMap = Map<String, Set<String>>.from(
      state.bonusWordsByLevel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
    bonusMap.putIfAbsent(levelId, () => <String>{}).add(upper);

    final learned = addToDictionary
        ? (Set<String>.from(state.learnedWords)..add(upper))
        : state.learnedWords;

    await _update(
      state.copyWith(
        bonusWordsByLevel: bonusMap,
        bonusJarCount: state.bonusJarCount + 1,
        learnedWords: learned,
      ),
    );
  }

  Future<int> collectBonusJarReward() async {
    if (!state.canCollectBonusJar) return 0;
    final remaining = state.bonusJarCount - GameConstants.bonusJarThreshold;
    final reward = GameConstants.bonusJarReward;
    await _update(
      state.copyWith(
        bonusJarCount: remaining < 0 ? 0 : remaining,
        coins: state.coins + reward,
      ),
    );
    return reward;
  }

  Future<bool> spendCoins(int cost) async {
    if (cost <= 0) return true;
    if (state.coins < cost) return false;
    await _update(state.copyWith(coins: state.coins - cost));
    return true;
  }

  Future<void> addCoins(int amount) async {
    if (amount <= 0) return;
    await _update(state.copyWith(coins: state.coins + amount));
  }

  Future<void> recordRecentReplay(String levelId) async {
    final next = List<String>.from(state.recentReplayLevelIds)
      ..remove(levelId)
      ..add(levelId);
    while (next.length > GameConstants.replayNoRepeatWindow) {
      next.removeAt(0);
    }
    await _update(state.copyWith(recentReplayLevelIds: next));
  }

  Future<void> recordSubstitutions({
    required String levelId,
    required Map<String, String> slotUpdates,
  }) async {
    if (slotUpdates.isEmpty) return;
    final nextMap = Map<String, Map<String, String>>.from(
      state.substitutedWordsByLevel.map(
        (lk, lv) => MapEntry(lk, Map<String, String>.from(lv)),
      ),
    );
    final levelSubs = nextMap.putIfAbsent(levelId, () => <String, String>{});
    for (final entry in slotUpdates.entries) {
      levelSubs[entry.key] = entry.value.toUpperCase();
    }
    await _update(state.copyWith(substitutedWordsByLevel: nextMap));
  }

  Future<bool> unlockClue({
    required String levelId,
    required String word,
    required ClueType clueType,
  }) async {
    final upper = word.toUpperCase();
    final existing = state.unlockedCluesFor(levelId, upper);
    if (existing.contains(clueType)) return true;

    final cost = clueType.cost;
    if (state.coins < cost) return false;

    final cluesMap = Map<String, Map<String, Set<String>>>.from(
      state.unlockedCluesByLevel.map(
        (lk, lv) => MapEntry(
          lk,
          lv.map((wk, wv) => MapEntry(wk, Set<String>.from(wv))),
        ),
      ),
    );
    cluesMap
        .putIfAbsent(levelId, () => <String, Set<String>>{})
        .putIfAbsent(upper, () => <String>{})
        .add(clueType.name);

    await _update(
      state.copyWith(
        coins: state.coins - cost,
        unlockedCluesByLevel: cluesMap,
      ),
    );
    return true;
  }

  Future<bool> revealLetterCell({
    required String levelId,
    required String word,
    required int row,
    required int col,
    required int cost,
  }) async {
    final upper = word.toUpperCase();
    final key = GameProgress.cellKey(row, col);
    if (state.coins < cost) return false;

    final revealedMap = Map<String, Set<String>>.from(
      state.revealedCellsByLevel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
    revealedMap.putIfAbsent(levelId, () => <String>{}).add(key);

    final countMap = Map<String, Map<String, int>>.from(
      state.letterRevealCountByLevel.map(
        (lk, lv) => MapEntry(lk, Map<String, int>.from(lv)),
      ),
    );
    final levelCounts = countMap.putIfAbsent(levelId, () => <String, int>{});
    levelCounts[upper] = (levelCounts[upper] ?? 0) + 1;

    await _update(
      state.copyWith(
        coins: state.coins - cost,
        revealedCellsByLevel: revealedMap,
        letterRevealCountByLevel: countMap,
      ),
    );
    return true;
  }

  Future<int> markLevelCompleted(LevelModel level) async {
    final alreadyCompleted = state.isLevelCompleted(level.id);
    final completedIds = Set<String>.from(state.completedLevelIds)..add(level.id);

    var reward = 0;
    var dailyDates = state.completedDailyDates;
    var streak = state.dailyStreak;
    var lastDaily = state.lastDailyDate;
    var endlessStreak = state.endlessNoHintStreak;
    var bestEndlessStreak = state.bestEndlessNoHintStreak;

    if (level.isDaily) {
      final today = DateKey.today();
      if (!state.completedDailyDates.contains(today)) {
        dailyDates = Set<String>.from(state.completedDailyDates)..add(today);
        if (state.lastDailyDate == DateKey.yesterday()) {
          streak = state.dailyStreak + 1;
        } else {
          streak = 1;
        }
        lastDaily = today;
        reward = GameConstants.dailyPuzzleReward;
      }
    } else if (!alreadyCompleted) {
      final peakBonus = LevelProfile.forLevel(level.number).coinBonus;
      reward = GameConstants.levelBaseReward +
          level.words.length * GameConstants.levelPerWordReward +
          peakBonus;

      if (level.number > WonderPalette.campaignLevelCount) {
        if (!state.usedAnyHintOn(level.id)) {
          endlessStreak += 1;
          if (endlessStreak > bestEndlessStreak) {
            bestEndlessStreak = endlessStreak;
          }
        } else {
          endlessStreak = 0;
        }
      }
    }

    await _update(
      state.copyWith(
        coins: state.coins + reward,
        completedLevelIds: completedIds,
        completedDailyDates: dailyDates,
        dailyStreak: streak,
        lastDailyDate: lastDaily,
        endlessNoHintStreak: endlessStreak,
        bestEndlessNoHintStreak: bestEndlessStreak,
      ),
    );
    return reward;
  }

  Future<void> resetAllProgress() async {
    await ref.read(progressRepositoryProvider).clear();
    state = GameProgress.initial();
  }
}

final progressProvider = NotifierProvider<ProgressNotifier, GameProgress>(
  ProgressNotifier.new,
);

/// Returns the first incomplete campaign level (`level_1`, `level_2`, ...)
/// driven deterministically by Bucket 1 + the 5-level wave curve.
LevelModel resolveCurrentLevel(GameContent content, GameProgress progress) {
  var num = 1;
  while (progress.isLevelCompleted(LevelGenerator.idForNumber(num))) {
    num++;
  }
  return content.level(num);
}

/// Checks whether a level (`level_N`) is unlocked.
bool isLevelUnlocked(
  GameContent content,
  GameProgress progress,
  LevelModel target,
) {
  if (target.number <= 1) return true;
  if (progress.isLevelCompleted(target.id)) return true;
  return progress.isLevelCompleted(LevelGenerator.idForNumber(target.number - 1));
}

/// Picks a random completed level (`level_N`) while avoiding the last
/// [GameConstants.replayNoRepeatWindow] (7) replayed levels whenever possible.
/// If all completed levels are inside the recent window, picks the
/// least-recently replayed level so even smaller pools cycle smoothly.
LevelModel? pickRandomCompletedLevel(
  GameContent content,
  GameProgress progress, {
  Random? random,
}) {
  final completed = <LevelModel>[];
  for (final id in progress.completedLevelIds) {
    if (id.startsWith('level_')) {
      final lv = content.findLevelById(id);
      if (lv != null) completed.add(lv);
    }
  }
  if (completed.isEmpty) return null;
  if (completed.length == 1) return completed.first;

  final recent = progress.recentReplayLevelIds;
  final fresh = completed.where((l) => !recent.contains(l.id)).toList();
  if (fresh.isNotEmpty) {
    final rng = random ?? Random();
    return fresh[rng.nextInt(fresh.length)];
  }

  // Fallback: every completed level is in recent history — pick the oldest one.
  final byId = {for (final l in completed) l.id: l};
  for (final id in recent) {
    final match = byId[id];
    if (match != null) return match;
  }

  final rng = random ?? Random();
  return completed[rng.nextInt(completed.length)];
}
