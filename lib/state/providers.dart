import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/services/audio_service.dart';
import 'package:wow_clone/core/services/haptics_service.dart';
import 'package:wow_clone/core/utils/date_key.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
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
  }) async {
    final upper = word.toUpperCase();
    final foundMap = Map<String, Set<String>>.from(
      state.foundWordsByLevel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
    foundMap.putIfAbsent(levelId, () => <String>{}).add(upper);

    final learned = Set<String>.from(state.learnedWords)..add(upper);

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
  }) async {
    final upper = word.toUpperCase();
    final bonusMap = Map<String, Set<String>>.from(
      state.bonusWordsByLevel.map((k, v) => MapEntry(k, Set<String>.from(v))),
    );
    bonusMap.putIfAbsent(levelId, () => <String>{}).add(upper);

    final learned = Set<String>.from(state.learnedWords)..add(upper);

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
      reward = GameConstants.levelBaseReward +
          level.words.length * GameConstants.levelPerWordReward;
    }

    await _update(
      state.copyWith(
        coins: state.coins + reward,
        completedLevelIds: completedIds,
        completedDailyDates: dailyDates,
        dailyStreak: streak,
        lastDailyDate: lastDaily,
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

/// Returns the first incomplete campaign level, or the final level if all done.
LevelModel resolveCurrentLevel(GameContent content, GameProgress progress) {
  final levels = content.allCampaignLevels;
  for (final level in levels) {
    if (!progress.isLevelCompleted(level.id)) {
      return level;
    }
  }
  return levels.last;
}

/// Checks whether a campaign level is unlocked (Level 1 always unlocked,
/// subsequent levels unlock once the previous level is completed).
bool isLevelUnlocked(
  GameContent content,
  GameProgress progress,
  LevelModel target,
) {
  final levels = content.allCampaignLevels;
  final idx = levels.indexWhere((l) => l.id == target.id);
  if (idx <= 0) return true;
  if (progress.isLevelCompleted(target.id)) return true;
  return progress.isLevelCompleted(levels[idx - 1].id);
}
