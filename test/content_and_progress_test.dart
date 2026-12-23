import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/data/repositories/content_repository.dart';
import 'package:wow_clone/features/dictionary/dictionary_screen.dart';
import 'package:wow_clone/state/game_controller.dart';
import 'package:wow_clone/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  test('Generated levels 1-20 and daily puzzles load and validate cleanly',
      () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();

    expect(content.dailyTemplates.length, 7);
    expect(content.validBonusWords.length, greaterThan(20000));
    expect(
      content.bonusWordMeta.length,
      content.validBonusWords.length,
      reason: 'Every Bucket 2 word must have offline metadata',
    );
    expect(content.findMeta('TICK')?.meaning, isNotEmpty);
    expect(content.findMeta('SIC')?.meaning, isNotEmpty);
    expect(content.findMeta('HAPPILY')?.synonyms, isNotEmpty);
    expect(content.findMeta('HAPPILY')?.antonyms, isNotEmpty);
    expect(content.findMeta('HAPPILY')?.example, isNotEmpty);

    // Check first 25 generated levels (Easy 1–10 + Easy+ 11–20 + Medium 21–25)
    // and verify zero crossing conflicts AND no repeats within the last 7 levels.
    final recentByLevel = <int, Set<String>>{};
    for (var n = 1; n <= 25; n++) {
      final lv = content.level(n);
      expect(lv.id, 'level_$n');
      expect(lv.number, n);
      expect(lv.words.length, greaterThanOrEqualTo(2));
      assertValidGrid(lv);
      expect(hasValidCrossings(lv.words), isTrue);

      for (var prev = n - 7; prev < n; prev++) {
        if (prev < 1) continue;
        final overlap = lv.wordSet.intersection(recentByLevel[prev]!);
        expect(
          overlap,
          isEmpty,
          reason:
              'Level $n repeated word(s) $overlap from Level $prev (7-level cooldown)',
        );
      }
      recentByLevel[n] = lv.wordSet;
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
      completedLevelIds: {'level_1', 'level_2'},
      foundWordsByLevel: {
        'level_1': {'CARE', 'RACE'},
      },
      bonusWordsByLevel: {
        'level_1': {'CAR'},
      },
      unlockedCluesByLevel: {
        'level_1': {
          'ACRE': {'meaning', 'synonym'},
        },
      },
      revealedCellsByLevel: {
        'level_1': {'0,0', '0,1'},
      },
      letterRevealCountByLevel: {
        'level_1': {'CARE': 2},
      },
      bonusJarCount: 3,
      learnedWords: {'CARE', 'RACE', 'CAR'},
      completedDailyDates: {'2026-12-20'},
      dailyStreak: 4,
      lastDailyDate: '2026-12-20',
      soundEnabled: false,
      hapticsEnabled: true,
      onboardingSeen: true,
      endlessNoHintStreak: 6,
      bestEndlessNoHintStreak: 9,
    );

    final restored = GameProgress.fromJson(original.toJson());
    expect(restored.coins, 245);
    expect(restored.completedLevelIds, {'level_1', 'level_2'});
    expect(restored.foundWordsFor('level_1'), {'CARE', 'RACE'});
    expect(restored.bonusWordsFor('level_1'), {'CAR'});
    expect(
      restored.unlockedCluesFor('level_1', 'ACRE'),
      {ClueType.meaning, ClueType.synonym},
    );
    expect(restored.revealedCellsFor('level_1'), {'0,0', '0,1'});
    expect(restored.letterRevealCountFor('level_1', 'CARE'), 2);
    expect(restored.bonusJarCount, 3);
    expect(restored.learnedWords, {'CARE', 'RACE', 'CAR'});
    expect(restored.dailyStreak, 4);
    expect(restored.soundEnabled, isFalse);
    expect(restored.onboardingSeen, isTrue);
    expect(restored.endlessNoHintStreak, 6);
    expect(restored.bestEndlessNoHintStreak, 9);
  });

  test('10 distinct chapters cover L1–100 and Endless Horizon tracks No-Hint Streak',
      () async {
    expect(WonderPalette.chapters.length, 10);
    expect(WonderPalette.campaignLevelCount, 100);
    final titles = WonderPalette.chapters.map((c) => c.title).toSet();
    expect(titles.length, 10);
    expect(WonderPalette.themeForLevel(1).title, 'Sunlit Giza');
    expect(WonderPalette.themeForLevel(10).title, 'Sunlit Giza');
    expect(WonderPalette.themeForLevel(11).title, 'Aegean Breeze');
    expect(WonderPalette.themeForLevel(100).title, 'Ivory Citadel');
    expect(WonderPalette.themeForLevel(101).title, 'Endless Horizon');

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(progressProvider.notifier);
    LevelModel dummyLevel(int n) => LevelModel(
          id: 'level_$n',
          number: n,
          title: 'Level $n',
          wonderId: WonderPalette.themeForLevel(n).id,
          wonderTitle: WonderPalette.themeForLevel(n).title,
          palette: WonderPalette.themeForLevel(n).palette,
          letters: const ['S', 'T', 'A', 'R'],
          rows: 1,
          cols: 4,
          words: const [],
          bonusWords: const [],
        );

    expect(container.read(progressProvider).isEndlessUnlocked, isFalse);
    await notifier.markLevelCompleted(dummyLevel(100));
    expect(container.read(progressProvider).isEndlessUnlocked, isTrue);
    expect(container.read(progressProvider).endlessLevelsCleared, 0);

    // Flawless Endless clear 1 & 2 -> streak grows to 2, best = 2.
    await notifier.markLevelCompleted(dummyLevel(101));
    await notifier.markLevelCompleted(dummyLevel(102));
    expect(container.read(progressProvider).endlessLevelsCleared, 2);
    expect(container.read(progressProvider).endlessNoHintStreak, 2);
    expect(container.read(progressProvider).bestEndlessNoHintStreak, 2);

    // Using a hint on Endless Level 103 resets current streak while keeping Best = 2.
    await notifier.unlockClue(
      levelId: 'level_103',
      word: 'STAR',
      clueType: ClueType.meaning,
    );
    await notifier.markLevelCompleted(dummyLevel(103));
    expect(container.read(progressProvider).endlessLevelsCleared, 3);
    expect(container.read(progressProvider).endlessNoHintStreak, 0);
    expect(container.read(progressProvider).bestEndlessNoHintStreak, 2);
  });

  test('Semantic clue unlocking, bonus jar, and level completion economy',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final level = content.level(1);

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final initialCoins = container.read(progressProvider).coins;
    expect(initialCoins, GameConstants.startingCoins);

    final controller =
        container.read(gameSessionProvider(GameSessionKey(level)).notifier);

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
          level.words.length * GameConstants.levelPerWordReward +
          LevelProfile.forLevel(level.number).coinBonus,
    );
    expect(container.read(progressProvider).isLevelCompleted(level.id), isTrue);

    final dup = await controller.submitWord(level.words.first.word);
    expect(dup.kind, SubmitFeedbackKind.alreadyFound);
  });

  test('Reveal letter charges 30 then +5 per next letter and auto-solves word',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final level = content.level(1);

    final targetWord =
        level.words.reduce((a, b) => a.length >= b.length ? a : b);
    expect(targetWord.length, greaterThanOrEqualTo(4));

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    // Enough coins for progressive reveals on every letter of targetWord
    final totalNeeded = List.generate(
      targetWord.length,
      (i) => GameConstants.letterRevealCost(i),
    ).fold<int>(0, (s, c) => s + c);
    await container
        .read(progressRepositoryProvider)
        .save(GameProgress.initial().copyWith(coins: totalNeeded));
    container.invalidate(progressProvider);

    final controller =
        container.read(gameSessionProvider(GameSessionKey(level)).notifier);

    var remainingCoins = totalNeeded;
    RevealLetterResult? lastRes;
    for (var i = 0; i < targetWord.length; i++) {
      final expectedCost = GameConstants.letterRevealCost(i);
      lastRes = await controller.revealLetter(targetWord.word);
      expect(lastRes.success, isTrue);
      expect(lastRes.costPaid, expectedCost);
      expect(lastRes.letter, targetWord.word[i]);
      remainingCoins -= expectedCost;
      expect(container.read(progressProvider).coins, remainingCoins);
    }

    expect(lastRes?.completedWords, contains(targetWord.word));
    expect(container.read(progressProvider).coins, 0);
    expect(
      container.read(progressProvider).foundWordsFor(level.id),
      contains(targetWord.word),
    );

    final other = level.words.firstWhere(
      (w) => !container
          .read(progressProvider)
          .foundWordsFor(level.id)
          .contains(w.word),
    );
    final blocked = await controller.revealLetter(other.word);
    expect(blocked.success, isFalse);
  });

  test('GameProgress.fromJson stays backward-compatible without reveal keys',
      () {
    final legacy = GameProgress.fromJson({
      'coins': 80,
      'completedLevelIds': ['level_1'],
    });
    expect(legacy.coins, 80);
    expect(legacy.revealedCellsFor('level_1'), isEmpty);
    expect(legacy.letterRevealCountFor('level_1', 'CARE'), 0);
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

    // Find a generated level containing both 3-letter and 4+ letter words.
    final level = List.generate(10, (i) => content.level(i + 1)).firstWhere(
      (l) =>
          l.words.any((w) => w.length == 3) &&
          l.words.any((w) => w.length >= 4),
    );

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final controller =
        container.read(gameSessionProvider(GameSessionKey(level)).notifier);

    for (var i = 0; i < 15; i++) {
      controller.clearSelectedWord();
      final picked = controller.resolveTargetWord();
      expect(picked, isNotNull);
      expect(picked!.length, greaterThanOrEqualTo(4));
    }

    final threeLetter = level.words.firstWhere((w) => w.length == 3);
    controller.selectWordForClue(threeLetter.word);
    expect(controller.resolveTargetWord()?.word, threeLetter.word);

    controller.clearSelectedWord();
    for (final w in level.words.where((w) => w.length >= 4)) {
      await controller.submitWord(w.word);
    }
    final fallback = controller.resolveTargetWord();
    expect(fallback, isNotNull);
    expect(fallback!.length, 3);
  });

  test('pickRandomCompletedLevel avoids the last 7 replayed levels', () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final levels = List.generate(10, (i) => content.level(i + 1));
    final recent7 = levels.take(7).map((l) => l.id).toList();

    final progress = GameProgress.initial().copyWith(
      completedLevelIds: levels.map((l) => l.id).toSet(),
      recentReplayLevelIds: recent7,
    );

    for (var i = 0; i < 20; i++) {
      final picked = pickRandomCompletedLevel(content, progress);
      expect(picked, isNotNull);
      expect(recent7.contains(picked!.id), isFalse);
    }

    final smallSet = levels.take(4).toList();
    final smallRecent = [
      smallSet[2].id,
      smallSet[0].id,
      smallSet[3].id,
      smallSet[1].id,
    ];
    final smallProgress = GameProgress.initial().copyWith(
      completedLevelIds: smallSet.map((l) => l.id).toSet(),
      recentReplayLevelIds: smallRecent,
    );
    expect(
      pickRandomCompletedLevel(content, smallProgress)?.id,
      smallSet[2].id,
    );
  });

  test('Practice replay starts blank, preserves progress, and awards +5 coins',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final level = content.level(1);

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final normalCtrl =
        container.read(gameSessionProvider(GameSessionKey(level)).notifier);
    for (final w in level.words) {
      await normalCtrl.submitWord(w.word);
    }
    expect(container.read(progressProvider).isLevelCompleted(level.id), isTrue);
    final coinsAfterCampaign = container.read(progressProvider).coins;

    final practiceKey = GameSessionKey(level, isPractice: true);
    final practiceState = container.read(gameSessionProvider(practiceKey));
    expect(practiceState.practiceFoundWords, isEmpty);
    expect(practiceState.isCompleted, isFalse);

    final practiceCtrl = container.read(gameSessionProvider(practiceKey).notifier);
    SubmitResult? finalRes;
    for (final w in level.words) {
      finalRes = await practiceCtrl.submitWord(w.word);
    }
    expect(finalRes?.levelJustCompleted, isTrue);
    expect(finalRes?.rewardEarned, GameConstants.practiceReplayReward);
    expect(
      container.read(progressProvider).coins,
      coinsAfterCampaign + GameConstants.practiceReplayReward,
    );
    expect(container.read(progressProvider).isLevelCompleted(level.id), isTrue);
  });

  test('Dictionary wildcard and plain search behave accurately', () {
    const warm = WordMeta(
      word: 'WARM',
      meaning: 'Having comfortable moderate heat.',
      synonyms: ['cozy', 'toasty'],
      antonyms: ['cold'],
      example: 'A ____ breeze drifted by.',
    );
    const care = WordMeta(
      word: 'CARE',
      meaning: 'Serious attention or protection.',
      synonyms: ['concern'],
      antonyms: ['neglect'],
      example: 'Handle with ____.',
    );

    expect(matchesDictionaryQuery(warm, 'w*'), isTrue);
    expect(matchesDictionaryQuery(care, 'w*'), isFalse);
    expect(matchesDictionaryQuery(care, '*re'), isTrue);
    expect(matchesDictionaryQuery(warm, '*re'), isFalse);
    expect(matchesDictionaryQuery(care, 'c?re'), isTrue);
    expect(matchesDictionaryQuery(care, 'c?r'), isFalse);
    expect(matchesDictionaryQuery(warm, '*ar*'), isTrue);
    expect(matchesDictionaryQuery(warm, 'cozy'), isTrue);
    expect(matchesDictionaryQuery(warm, 'heat'), isTrue);
    expect(matchesDictionaryQuery(care, 'cozy'), isFalse);
    expect(matchesDictionaryQuery(care, '   '), isTrue);
  });
}
