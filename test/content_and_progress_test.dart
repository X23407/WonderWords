import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/repositories/content_repository.dart';
import 'package:wow_clone/state/game_controller.dart';
import 'package:wow_clone/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  bool canFormWord(String word, List<String> letters) {
    final counts = <String, int>{};
    for (final l in letters) {
      counts[l.toUpperCase()] = (counts[l.toUpperCase()] ?? 0) + 1;
    }
    for (final rune in word.toUpperCase().runes) {
      final ch = String.fromCharCode(rune);
      final left = counts[ch] ?? 0;
      if (left <= 0) return false;
      counts[ch] = left - 1;
    }
    return true;
  }

  void assertValidGrid(LevelModel level) {
    final grid = <(int, int), String>{};
    for (final w in level.words) {
      expect(
        canFormWord(w.word, level.letters),
        isTrue,
        reason: '${level.id}: ${w.word} cannot be formed from ${level.letters}',
      );
      expect(
        w.meta.meaning.trim(),
        isNotEmpty,
        reason: '${level.id}: ${w.word} must have a meaning clue',
      );
      for (final cell in w.cells) {
        expect(cell.$1 >= 0 && cell.$1 < level.rows, isTrue);
        expect(cell.$2 >= 0 && cell.$2 < level.cols, isTrue);
        final ch = w.charAt(cell.$1, cell.$2);
        if (grid.containsKey(cell)) {
          expect(grid[cell], equals(ch),
              reason: '${level.id}: crossing conflict at $cell');
        } else {
          grid[cell] = ch;
        }
      }
    }
  }

  test('All bundled wonders, levels, and daily puzzles load and validate', () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();

    expect(content.wonders.length, 4);
    expect(content.allCampaignLevels.length, 18);
    expect(content.dailyTemplates.length, 7);

    final totalCampaignWords = content.allCampaignLevels
        .fold<int>(0, (sum, l) => sum + l.words.length);
    expect(totalCampaignWords, greaterThanOrEqualTo(95));
    expect(totalCampaignWords, lessThanOrEqualTo(115));

    for (final level in content.allCampaignLevels) {
      assertValidGrid(level);
    }

    for (var i = 0; i < content.dailyTemplates.length; i++) {
      final daily = LevelModel.fromDailyJson(
        content.dailyTemplates[i],
        dateKey: '2026-12-${10 + i}',
      );
      assertValidGrid(daily);
    }
  });

  test('GameProgress JSON round-trip preserves all fields', () {
    final original = GameProgress.initial().copyWith(
      coins: 245,
      completedLevelIds: {'giza_1', 'giza_2'},
      foundWordsByLevel: {
        'giza_1': {'CARE', 'RACE'},
      },
      bonusWordsByLevel: {
        'giza_1': {'CAR'},
      },
      unlockedCluesByLevel: {
        'giza_1': {
          'ACRE': {'meaning', 'synonym'},
        },
      },
      revealedCellsByLevel: {
        'giza_1': {'0,0', '0,1'},
      },
      letterRevealCountByLevel: {
        'giza_1': {'CARE': 2},
      },
      bonusJarCount: 3,
      learnedWords: {'CARE', 'RACE', 'CAR'},
      completedDailyDates: {'2026-12-20'},
      dailyStreak: 4,
      lastDailyDate: '2026-12-20',
      soundEnabled: false,
      hapticsEnabled: true,
      onboardingSeen: true,
    );

    final restored = GameProgress.fromJson(original.toJson());
    expect(restored.coins, 245);
    expect(restored.completedLevelIds, {'giza_1', 'giza_2'});
    expect(restored.foundWordsFor('giza_1'), {'CARE', 'RACE'});
    expect(restored.bonusWordsFor('giza_1'), {'CAR'});
    expect(
      restored.unlockedCluesFor('giza_1', 'ACRE'),
      {ClueType.meaning, ClueType.synonym},
    );
    expect(restored.revealedCellsFor('giza_1'), {'0,0', '0,1'});
    expect(restored.letterRevealCountFor('giza_1', 'CARE'), 2);
    expect(restored.bonusJarCount, 3);
    expect(restored.learnedWords, {'CARE', 'RACE', 'CAR'});
    expect(restored.dailyStreak, 4);
    expect(restored.soundEnabled, isFalse);
    expect(restored.onboardingSeen, isTrue);
  });

  test('Semantic clue unlocking, bonus jar, and level completion economy', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final level = content.allCampaignLevels.first;

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final initialCoins = container.read(progressProvider).coins;
    expect(initialCoins, GameConstants.startingCoins);

    final controller = container.read(gameSessionProvider(level).notifier);

    // Unlock a meaning clue once (charges coins)
    final firstWord = level.words.first.word;
    final unlocked = await controller.unlockSemanticClue(
      word: firstWord,
      clueType: ClueType.meaning,
    );
    expect(unlocked, isTrue);
    expect(
      container.read(progressProvider).coins,
      initialCoins - GameConstants.meaningHintCost,
    );

    // Unlocking the same clue again does not double-charge
    final unlockedAgain = await controller.unlockSemanticClue(
      word: firstWord,
      clueType: ClueType.meaning,
    );
    expect(unlockedAgain, isTrue);
    expect(
      container.read(progressProvider).coins,
      initialCoins - GameConstants.meaningHintCost,
    );

    // Bonus words fill the jar and reward coins on collect
    for (var i = 0; i < GameConstants.bonusJarThreshold; i++) {
      await container.read(progressProvider.notifier).recordBonusWord(
            levelId: level.id,
            word: 'BONUS$i',
          );
    }
    expect(container.read(progressProvider).canCollectBonusJar, isTrue);
    final beforeCollect = container.read(progressProvider).coins;
    final jarReward =
        await container.read(progressProvider.notifier).collectBonusJarReward();
    expect(jarReward, GameConstants.bonusJarReward);
    expect(
      container.read(progressProvider).coins,
      beforeCollect + GameConstants.bonusJarReward,
    );

    // Invalid word
    final invalid = await controller.submitWord('ZZZZ');
    expect(invalid.kind, SubmitFeedbackKind.invalid);

    // Solve all words to finish the level
    SubmitResult? finalResult;
    for (final w in level.words) {
      finalResult = await controller.submitWord(w.word);
    }
    expect(finalResult?.levelJustCompleted, isTrue);
    expect(
      finalResult?.rewardEarned,
      GameConstants.levelBaseReward +
          level.words.length * GameConstants.levelPerWordReward,
    );
    expect(container.read(progressProvider).isLevelCompleted(level.id), isTrue);

    // Re-submitting found word returns alreadyFound
    final dup = await controller.submitWord(level.words.first.word);
    expect(dup.kind, SubmitFeedbackKind.alreadyFound);
  });

  test('Reveal letter charges 30 then +5 per next letter and auto-solves word',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final level = content.allCampaignLevels.first; // giza_1

    // Pick the longest word in giza_1 (4 letters)
    final targetWord =
        level.words.reduce((a, b) => a.length >= b.length ? a : b);
    expect(targetWord.length, greaterThanOrEqualTo(4));

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    // Give enough coins for 4 progressive reveals (30+35+40+45 = 150)
    await container.read(progressProvider.notifier).recordBonusWord(
          levelId: level.id,
          word: 'CAR',
        );
    final prefsWithCoins = GameProgress.initial().copyWith(coins: 150);
    await container.read(progressRepositoryProvider).save(prefsWithCoins);
    container.invalidate(progressProvider);

    final controller = container.read(gameSessionProvider(level).notifier);

    // 1st reveal: 30 coins
    final r1 = await controller.revealLetter(targetWord.word);
    expect(r1.success, isTrue);
    expect(r1.costPaid, 30);
    expect(r1.letter, targetWord.word[0]);
    expect(container.read(progressProvider).coins, 120);
    expect(
      container.read(progressProvider).letterRevealCountFor(level.id, targetWord.word),
      1,
    );

    // 2nd reveal: 35 coins
    final r2 = await controller.revealLetter(targetWord.word);
    expect(r2.success, isTrue);
    expect(r2.costPaid, 35);
    expect(r2.letter, targetWord.word[1]);
    expect(container.read(progressProvider).coins, 85);

    // 3rd reveal: 40 coins
    final r3 = await controller.revealLetter(targetWord.word);
    expect(r3.success, isTrue);
    expect(r3.costPaid, 40);
    expect(r3.letter, targetWord.word[2]);
    expect(container.read(progressProvider).coins, 45);

    // 4th reveal: 45 coins -> solves the word automatically
    final r4 = await controller.revealLetter(targetWord.word);
    expect(r4.success, isTrue);
    expect(r4.costPaid, 45);
    expect(r4.letter, targetWord.word[3]);
    expect(r4.completedWords, contains(targetWord.word));
    expect(container.read(progressProvider).coins, 0);
    expect(
      container.read(progressProvider).foundWordsFor(level.id),
      contains(targetWord.word),
    );

    // Rejects when player cannot afford another word's first reveal (30 coins)
    final other = level.words.firstWhere(
      (w) => !container.read(progressProvider).foundWordsFor(level.id).contains(w.word),
    );
    final blocked = await controller.revealLetter(other.word);
    expect(blocked.success, isFalse);
  });

  test('GameProgress.fromJson stays backward-compatible without reveal keys', () {
    final legacy = GameProgress.fromJson({
      'coins': 80,
      'completedLevelIds': ['giza_1'],
    });
    expect(legacy.coins, 80);
    expect(legacy.revealedCellsFor('giza_1'), isEmpty);
    expect(legacy.letterRevealCountFor('giza_1', 'CARE'), 0);
    expect(legacy.toastDurationSeconds, GameConstants.defaultToastSeconds);
  });

  test('Toast duration setting persists and clamps to valid range', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(
      container.read(progressProvider).toastDurationSeconds,
      GameConstants.defaultToastSeconds,
    );

    await container.read(progressProvider.notifier).setToastDurationSeconds(7);
    expect(container.read(progressProvider).toastDurationSeconds, 7);

    await container.read(progressProvider.notifier).setToastDurationSeconds(99);
    expect(
      container.read(progressProvider).toastDurationSeconds,
      GameConstants.maxToastSeconds,
    );

    await container.read(progressProvider.notifier).setToastDurationSeconds(0);
    expect(
      container.read(progressProvider).toastDurationSeconds,
      GameConstants.minToastSeconds,
    );
  });

  test('resolveTargetWord respects highlight and avoids 3-letter words first',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    // giza_1 contains 3-letter words (ARC, EAR) and 4-letter words (CARE, RACE, ACRE)
    final level = content.allCampaignLevels.first;

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final controller = container.read(gameSessionProvider(level).notifier);

    // Without highlight, repeatedly picking must never choose a 3-letter word
    // while 4+ letter words remain unsolved.
    for (var i = 0; i < 15; i++) {
      controller.clearSelectedWord();
      final picked = controller.resolveTargetWord();
      expect(picked, isNotNull);
      expect(picked!.length, greaterThanOrEqualTo(4));
    }

    // Highlighted word always takes priority (even if it is 3 letters)
    final threeLetter = level.words.firstWhere((w) => w.length == 3);
    controller.selectWordForClue(threeLetter.word);
    expect(controller.resolveTargetWord()?.word, threeLetter.word);

    // Solve all 4+ letter words, clear selection -> now falls back to 3-letter word
    controller.clearSelectedWord();
    for (final w in level.words.where((w) => w.length >= 4)) {
      await controller.submitWord(w.word);
    }
    final fallback = controller.resolveTargetWord();
    expect(fallback, isNotNull);
    expect(fallback!.length, 3);
  });
}
