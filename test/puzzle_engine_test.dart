import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/crossword_generator.dart';
import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/puzzle/substitution_resolver.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/data/repositories/content_repository.dart';
import 'package:wow_clone/state/game_controller.dart';
import 'package:wow_clone/state/providers.dart';

WordMeta _meta(String word, [String meaning = 'test meaning']) => WordMeta(
      word: word.toUpperCase(),
      meaning: meaning,
      synonyms: const ['syn'],
      antonyms: const ['ant'],
      example: 'A ____ sentence.',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isSimpleSPluralOrVerb filters -s plurals while keeping singular -s words',
      () {
    final dict = {
      'RAT',
      'RATS',
      'CAT',
      'CATS',
      'FORT',
      'FORTS',
      'ACT',
      'ACTS',
      'NOTE',
      'NOTES',
      'THIS',
      'GLASS',
      'GRASS',
      'BUS',
      'GAS',
      'PASS',
    };

    expect(isSimpleSPluralOrVerb('RATS', dict), isTrue);
    expect(isSimpleSPluralOrVerb('CATS', dict), isTrue);
    expect(isSimpleSPluralOrVerb('FORTS', dict), isTrue);
    expect(isSimpleSPluralOrVerb('ACTS', dict), isTrue);
    expect(isSimpleSPluralOrVerb('NOTES', dict), isTrue);

    // Real singular words ending in S must NOT be filtered out.
    expect(isSimpleSPluralOrVerb('THIS', dict), isFalse);
    expect(isSimpleSPluralOrVerb('GLASS', dict), isFalse);
    expect(isSimpleSPluralOrVerb('GRASS', dict), isFalse);
    expect(isSimpleSPluralOrVerb('BUS', dict), isFalse);
    expect(isSimpleSPluralOrVerb('GAS', dict), isFalse);
    expect(isSimpleSPluralOrVerb('PASS', dict), isFalse);
  });

  test('CrosswordGenerator builds valid connected grid excluding -s plurals',
      () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final dict = content.buildFullDictionary();

    final generated = CrosswordGenerator.generateFromSeed(
      seedWord: 'CREST',
      dictionary: dict,
      id: 'dict_CREST',
      title: 'Dictionary Practice',
      wonderId: 'dictionary_practice',
      wonderTitle: 'Dictionary Practice',
      palette: WonderPalette.defaultDaily,
      random: Random(42),
    );

    expect(generated, isNotNull);
    expect(generated!.words.length, greaterThanOrEqualTo(2));

    final grid = <(int, int), String>{};
    for (final w in generated.words) {
      expect(canFormWord(w.word, generated.letters), isTrue);
      // No simple -s plural/verb should be placed as a target word.
      expect(
        isSimpleSPluralOrVerb(w.word, dict.keys.toSet()),
        isFalse,
        reason: 'Unexpected -s plural target: ${w.word}',
      );
      for (final pos in w.cells) {
        final ch = w.charAt(pos.$1, pos.$2);
        if (grid.containsKey(pos)) {
          expect(grid[pos], equals(ch));
        } else {
          grid[pos] = ch;
        }
      }
    }
  });

  test('SubstitutionResolver safely swaps matching words and enforces all guards',
      () {
    final dict = {
      'RIDE': _meta('RIDE', 'travel on horse or bike'),
      'RISE': _meta('RISE', 'move upward'),
      'ROSE': _meta('ROSE', 'a fragrant flower'),
      'RODE': _meta('RODE', 'past tense of ride'),
      'RIDER': _meta('RIDER', 'one who rides'),
      'RIDES': _meta('RIDES', 'plural of ride'),
      'EDGE': _meta('EDGE', 'outer border'),
      'ODES': _meta('ODES', 'poems'),
      'ODE': _meta('ODE', 'lyric poem'),
    };

    // RIDE (0,0 horizontal) crosses EDGE (0,3 vertical) on E.
    // Replacing RIDE -> RISE keeps E at (0,3) so zero crossing change!
    final level = LevelModel(
      id: 'sub_test',
      number: 1,
      title: 'Test',
      wonderId: 'w',
      wonderTitle: 'W',
      palette: WonderPalette.defaultDaily,
      letters: const ['R', 'I', 'D', 'E', 'E', 'S', 'O', 'G'],
      rows: 4,
      cols: 4,
      words: [
        CrosswordWord(
          word: 'RIDE',
          row: 0,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict['RIDE']!,
        ),
        CrosswordWord(
          word: 'EDGE',
          row: 0,
          col: 3,
          direction: WordDirection.vertical,
          meta: dict['EDGE']!,
        ),
      ],
      bonusWords: const ['RISE', 'ROSE', 'RODE'],
    );

    // 1. Valid same-length zero-conflict substitution succeeds.
    final ok = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'RISE',
      foundWords: const {},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict,
    );
    expect(ok, isNotNull);
    expect(ok!.originalWord, 'RIDE');
    expect(ok.substitutedWord, 'RISE');
    expect(ok.updatedLevel.wordSet.contains('RISE'), isTrue);
    expect(ok.updatedLevel.wordSet.contains('RIDE'), isFalse);

    // 2. Rejects when a hint-revealed letter conflicts (I at 0,1 blocks ROSE).
    final blockedByHint = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'ROSE',
      foundWords: const {},
      revealedCells: {GameProgress.cellKey(0, 1)}, // fixed 'I'
      unlockedCluesByWord: const {},
      dictionary: dict,
    );
    expect(blockedByHint, isNull);

    // 3. Rejects when the slot already has bought semantic clues.
    final blockedByClue = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'RISE',
      foundWords: const {},
      revealedCells: const {},
      unlockedCluesByWord: {
        'RIDE': {ClueType.meaning},
      },
      dictionary: dict,
    );
    expect(blockedByClue, isNull);

    // 4. Rejects awkward base + -s pair when RIDE is already on the board.
    final blockedPlural = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'RIDES',
      foundWords: const {},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict,
    );
    expect(blockedPlural, isNull);
  });

  test('SubstitutionResolver allows standalone -s plural like HOES when HOE is not on board',
      () {
    final dict = {
      'HORSE': _meta('HORSE', 'four-legged mammal for riding'),
      'ROSE': _meta('ROSE', 'a fragrant flower'),
      'HERO': _meta('HERO', 'a brave person'),
    };
    const bucket2 = {'HOE', 'HOES', 'HOSE'};
    final level = LevelModel(
      id: 'level_4_hoes_repro',
      number: 4,
      title: 'Level 4',
      wonderId: 'sunlit_giza',
      wonderTitle: 'Sunlit Giza',
      palette: WonderPalette.themeForLevel(4).palette,
      letters: const ['H', 'O', 'R', 'S', 'E'],
      rows: 4,
      cols: 5,
      words: [
        CrosswordWord(
          word: 'HORSE',
          row: 0,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict['HORSE']!,
        ),
        CrosswordWord(
          word: 'HERO',
          row: 0,
          col: 0,
          direction: WordDirection.vertical,
          meta: dict['HERO']!,
        ),
        CrosswordWord(
          word: 'ROSE',
          row: 0,
          col: 2,
          direction: WordDirection.vertical,
          meta: dict['ROSE']!,
        ),
      ],
      bonusWords: const ['HOES', 'HOSE'],
    );

    final sub = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'HOES',
      foundWords: const {'HORSE'},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict,
      validBonusWords: bucket2,
    );
    expect(sub, isNotNull);
    expect(sub!.originalWord, 'HERO');
    expect(sub.substitutedWord, 'HOES');
  });

  test('SubstitutionResolver accepts Bucket 2 bonus words like TICK without breaking board',
      () {
    final dict = {
      'STICK': _meta('STICK', 'a thin piece of wood'),
      'SIT': _meta('SIT', 'rest on a chair'),
      'SICK': _meta('SICK', 'feeling ill'),
    };
    const bucket2 = {'TICK', 'TICKS', 'SITS'};
    final level = LevelModel(
      id: 'level_8_repro',
      number: 8,
      title: 'Level 8',
      wonderId: 'aegean_breeze',
      wonderTitle: 'Aegean Breeze',
      palette: WonderPalette.themeForLevel(8).palette,
      letters: const ['S', 'T', 'I', 'C', 'K'],
      rows: 4,
      cols: 5,
      words: [
        CrosswordWord(
          word: 'STICK',
          row: 1,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict['STICK']!,
        ),
        CrosswordWord(
          word: 'SIT',
          row: 1,
          col: 0,
          direction: WordDirection.vertical,
          meta: dict['SIT']!,
        ),
        CrosswordWord(
          word: 'SICK',
          row: 0,
          col: 2,
          direction: WordDirection.vertical,
          meta: dict['SICK']!,
        ),
      ],
      bonusWords: const ['SIC'],
    );

    // TICK (Bucket 2) fits the unsolved _ I _ _ slot with zero conflicts and carries its rich meta.
    final tickMeta = WordMeta(
      word: 'TICK',
      meaning: 'A metallic tapping sound.',
      synonyms: const ['ticking'],
      antonyms: const [],
      example: 'He counted the ticks of the clock.',
    );
    final sub = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'TICK',
      foundWords: const {'STICK', 'SIT'},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict,
      validBonusWords: bucket2,
      bonusWordMeta: {'TICK': tickMeta},
    );
    expect(sub, isNotNull);
    expect(sub!.originalWord, 'SICK');
    expect(sub.substitutedWord, 'TICK');
    expect(sub.updatedLevel.wordSet.contains('TICK'), isTrue);
    expect(sub.updatedLevel.wordSet.contains('SICK'), isFalse);
    expect(
      sub.updatedLevel.words.firstWhere((w) => w.word == 'TICK').meta.meaning,
      'A metallic tapping sound.',
    );

    // Mismatched-length TICKS cannot replace 4-letter SICK.
    final blockedWrongLen = SubstitutionResolver.trySubstitute(
      level: level,
      candidateRaw: 'TICKS',
      foundWords: const {'STICK', 'SIT'},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict,
      validBonusWords: bucket2,
    );
    expect(blockedWrongLen, isNull);

    // Persisted Bucket 2 substitution restores cleanly with its meta on reload.
    final restored = applySavedSubstitutions(
      level: level,
      slotOverrides: {sub.slotKey: 'TICK'},
      dictionary: dict,
      validBonusWords: bucket2,
      bonusWordMeta: {'TICK': tickMeta},
    );
    expect(restored.wordSet.contains('TICK'), isTrue);
    expect(
      restored.words.firstWhere((w) => w.word == 'TICK').meta.meaning,
      'A metallic tapping sound.',
    );
  });

  test('SubstitutionResolver never corrupts unsolved crossing words (TCCENT & CARC repro)',
      () {
    // Repro 1 (Level 14): ACCENT (row 2 horiz) crosses ACE (col 0 vert) at (2,0)='A'.
    // EAT (row 4 horiz) crosses ACE at (4,0)='E'.
    // Substituting NET into EAT would change (4,0) to 'N', forcing col 0 to TEN/TAN
    // which would overwrite unsolved ACCENT[0] from 'A' to 'T' -> "TCCENT".
    final dict14 = {
      'ACCENT': _meta('ACCENT', 'distinctive pronunciation'),
      'ACE': _meta('ACE', 'expert or top card'),
      'ACT': _meta('ACT', 'take action'),
      'CAT': _meta('CAT', 'small feline'),
      'EAT': _meta('EAT', 'consume food'),
      'NET': _meta('NET', 'mesh fabric'),
      'TEN': _meta('TEN', 'number after nine'),
    };
    final level14 = LevelModel(
      id: 'level_14_repro',
      number: 14,
      title: 'Level 14',
      wonderId: 'kyoto_lantern',
      wonderTitle: 'Kyoto Lantern',
      palette: WonderPalette.themeForLevel(14).palette,
      letters: const ['C', 'A', 'C', 'N', 'E', 'T'],
      rows: 5,
      cols: 6,
      words: [
        CrosswordWord(
          word: 'ACCENT',
          row: 2,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict14['ACCENT']!,
        ),
        CrosswordWord(
          word: 'ACE',
          row: 2,
          col: 0,
          direction: WordDirection.vertical,
          meta: dict14['ACE']!,
        ),
        CrosswordWord(
          word: 'EAT',
          row: 4,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict14['EAT']!,
        ),
        CrosswordWord(
          word: 'CAT',
          row: 2,
          col: 2,
          direction: WordDirection.vertical,
          meta: dict14['CAT']!,
        ),
        CrosswordWord(
          word: 'ACT',
          row: 0,
          col: 5,
          direction: WordDirection.vertical,
          meta: dict14['ACT']!,
        ),
      ],
      bonusWords: const ['NET', 'TAN'],
    );

    final netSub = SubstitutionResolver.trySubstitute(
      level: level14,
      candidateRaw: 'NET',
      foundWords: const {'ACT', 'CAT'},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict14,
      validBonusWords: const {'TAN'},
    );
    expect(netSub, isNull);

    final tanSub = SubstitutionResolver.trySubstitute(
      level: level14,
      candidateRaw: 'TAN',
      foundWords: const {'ACT', 'CAT'},
      revealedCells: const {},
      unlockedCluesByWord: const {},
      dictionary: dict14,
      validBonusWords: const {'TAN'},
    );
    expect(tanSub, isNull);

    // Repro 2 (Level 10): Self-heal saved overrides that introduce a crossing
    // conflict (e.g. CARE ending in 'E' crossing ACRE having 'C' at (3,3) -> "CARC").
    final dict10 = {
      'REACH': _meta('REACH', 'extend to touch'),
      'RACE': _meta('RACE', 'speed contest'),
      'CHAR': _meta('CHAR', 'partially burn'),
      'AREA': _meta('AREA', 'a region or space'),
      'CARE': _meta('CARE', 'look after'),
      'ACRE': _meta('ACRE', 'measure of land'),
    };
    final level10 = LevelModel(
      id: 'level_10_repro',
      number: 10,
      title: 'Level 10',
      wonderId: 'aegean_breeze',
      wonderTitle: 'Aegean Breeze',
      palette: WonderPalette.themeForLevel(10).palette,
      letters: const ['H', 'R', 'A', 'A', 'C', 'E'],
      rows: 4,
      cols: 6,
      words: [
        CrosswordWord(
          word: 'REACH',
          row: 0,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict10['REACH']!,
        ),
        CrosswordWord(
          word: 'RACE',
          row: 0,
          col: 0,
          direction: WordDirection.vertical,
          meta: dict10['RACE']!,
        ),
        CrosswordWord(
          word: 'CHAR',
          row: 0,
          col: 3,
          direction: WordDirection.vertical,
          meta: dict10['CHAR']!,
        ),
        CrosswordWord(
          word: 'AREA',
          row: 3,
          col: 2,
          direction: WordDirection.horizontal,
          meta: dict10['AREA']!,
        ),
      ],
      bonusWords: const ['CARE', 'ACRE'],
    );
    expect(hasValidCrossings(level10.words), isTrue);

    final badReload = applySavedSubstitutions(
      level: level10,
      slotOverrides: const {
        '0,3,vertical': 'CARE', // (3,3) = 'E'
        '3,2,horizontal': 'ACRE', // (3,3) = 'C' -> conflict!
      },
      dictionary: dict10,
    );
    expect(hasValidCrossings(badReload.words), isTrue);
    expect(badReload.wordSet.contains('ACRE'), isFalse);
    expect(badReload.wordSet.contains('CHAR'), isTrue);
    expect(badReload.wordSet.contains('AREA'), isTrue);
  });

  test('GameSessionController persists substitution across fresh controller build',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final dict = {
      'RIDE': _meta('RIDE', 'travel on horse or bike'),
      'RISE': _meta('RISE', 'move upward'),
      'EDGE': _meta('EDGE', 'outer border'),
    };
    final level = LevelModel(
      id: 'camp_sub_1',
      number: 1,
      title: 'Level 1',
      wonderId: 'w',
      wonderTitle: 'W',
      palette: WonderPalette.defaultDaily,
      letters: const ['R', 'I', 'D', 'E', 'E', 'S', 'G'],
      rows: 4,
      cols: 4,
      words: [
        CrosswordWord(
          word: 'RIDE',
          row: 0,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict['RIDE']!,
        ),
        CrosswordWord(
          word: 'EDGE',
          row: 0,
          col: 3,
          direction: WordDirection.vertical,
          meta: dict['EDGE']!,
        ),
      ],
      bonusWords: const ['RISE'],
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        wordDictionaryProvider.overrideWithValue(dict),
      ],
    );
    addTearDown(container.dispose);

    final key = GameSessionKey(level);
    final res = await container.read(gameSessionProvider(key).notifier).submitWord('RISE');
    expect(res.kind, SubmitFeedbackKind.foundTarget);
    expect(res.word, 'RISE');
    expect(
      container.read(gameSessionProvider(key)).level.wordSet,
      contains('RISE'),
    );

    // Reload controller fresh -> persisted substitution must still be applied.
    container.invalidate(gameSessionProvider(key));
    expect(
      container.read(gameSessionProvider(key)).level.wordSet,
      contains('RISE'),
    );
    expect(
      container.read(progressProvider).foundWordsFor(level.id),
      contains('RISE'),
    );
  });

  test('GameProgress JSON round-trip preserves substitutedWordsByLevel', () {
    final original = GameProgress.initial().copyWith(
      substitutedWordsByLevel: {
        'giza_1': {'0,0,horizontal': 'RISE'},
      },
      recentReplayLevelIds: ['giza_1', 'giza_2'],
    );
    final restored = GameProgress.fromJson(original.toJson());
    expect(restored.substitutionsFor('giza_1'), {'0,0,horizontal': 'RISE'});
    expect(restored.recentReplayLevelIds, ['giza_1', 'giza_2']);

    // Backward compatible without new keys
    final legacy = GameProgress.fromJson({'coins': 50});
    expect(legacy.substitutionsFor('giza_1'), isEmpty);
    expect(legacy.recentReplayLevelIds, isEmpty);
  });

  test('Bucket 1 and Bucket 2 load cleanly, have O(1) lookup, and stay separated',
      () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();
    final dict = content.buildFullDictionary();

    // Bucket 1 rich dictionary
    expect(dict.length, greaterThanOrEqualTo(1800));
    expect(content.findMeta('WARM'), isNotNull);
    expect(content.findMeta('BRIDGE')?.meaning, isNotEmpty);

    // Bucket 2 valid bonus words
    expect(content.validBonusWords.length, greaterThanOrEqualTo(20000));
    expect(content.validBonusWords.contains('WARM'), isFalse); // no Bucket 1 dupes

    // Bitmask pre-filter works accurately
    final wheelMask = letterBitmask('CREST');
    expect((letterBitmask('REST') & ~wheelMask) == 0, isTrue);
    expect((letterBitmask('WARM') & ~wheelMask) == 0, isFalse);
  });

  test('Bucket 2 plain word goes to Bonus Jar when it cannot fit, and fills slot without polluting Dictionary when it fits',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final dict = {
      'STAR': _meta('STAR', 'a luminous ball of gas'),
      'ARTS': _meta('ARTS', 'creative fields'),
    };
    final level = LevelModel(
      id: 'b2_test',
      number: 1,
      title: 'Test',
      wonderId: 'w',
      wonderTitle: 'W',
      palette: WonderPalette.defaultDaily,
      letters: const ['S', 'T', 'A', 'R', 'P'],
      rows: 4,
      cols: 4,
      words: [
        CrosswordWord(
          word: 'STAR',
          row: 0,
          col: 0,
          direction: WordDirection.horizontal,
          meta: dict['STAR']!,
        ),
      ],
      bonusWords: const [],
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        wordDictionaryProvider.overrideWithValue(dict),
        validBonusWordsProvider.overrideWithValue({'PAR', 'TRAP'}),
        bonusWordMetaProvider.overrideWithValue({
          'PAR': WordMeta.plain('PAR', meaning: 'Standard score on a golf hole.'),
          'TRAP': WordMeta.plain('TRAP', meaning: 'A device for catching something.'),
        }),
      ],
    );
    addTearDown(container.dispose);

    final key = GameSessionKey(level);

    // 1. PAR (3 letters) cannot fit the 4-letter slot -> crisp Bonus Jar toast (no meaning clutter) + saved in Dictionary.
    final bonusRes =
        await container.read(gameSessionProvider(key).notifier).submitWord('PAR');
    expect(bonusRes.kind, SubmitFeedbackKind.foundBonus);
    expect(bonusRes.message, '+1 Bonus word!');
    expect(container.read(progressProvider).bonusJarCount, 1);
    expect(container.read(progressProvider).learnedWords.contains('PAR'), isTrue);

    // 2. TRAP (4 letters) fits the blank 4-letter slot cleanly -> accepted as target + saved in Dictionary.
    final fitRes =
        await container.read(gameSessionProvider(key).notifier).submitWord('TRAP');
    expect(fitRes.kind, SubmitFeedbackKind.foundTarget);
    expect(container.read(progressProvider).learnedWords.contains('TRAP'), isTrue);
  });

  test('LevelProfile applies 5-level wave from level 11+ and scales globally', () {
    // Onboarding 1–10: Easy, no wave peaks.
    for (var lv = 1; lv <= 10; lv++) {
      final p = LevelProfile.forLevel(lv);
      expect(p.maxDifficulty, 1);
      expect(p.isChapterPeak, isFalse);
    }

    // 5-level wave peaks at 15, 20, 25, 45...
    expect(LevelProfile.forLevel(15).isChapterPeak, isTrue);
    expect(LevelProfile.forLevel(20).isChapterPeak, isTrue);
    expect(LevelProfile.forLevel(25).isChapterPeak, isTrue);
    expect(LevelProfile.forLevel(45).isChapterPeak, isTrue);
    expect(LevelProfile.forLevel(16).waveStep, 0); // breather reset

    // Level 5 is strictly easier than Level 15, which is easier than Level 45.
    final l5 = LevelProfile.forLevel(5);
    final l15 = LevelProfile.forLevel(15);
    final l45 = LevelProfile.forLevel(45);
    expect(l5.maxWords < l15.maxWords, isTrue);
    expect(l15.maxWords < l45.maxWords, isTrue);
    expect(l5.maxDifficulty < l15.maxDifficulty, isTrue);
    expect(l15.maxDifficulty < l45.maxDifficulty, isTrue);
    expect(l45.coinBonus > l15.coinBonus, isTrue);
  });

  test('LevelGenerator is deterministic from Level 1 onward', () async {
    const repo = ContentRepository();
    final content = await repo.loadAll();

    final l1a = content.level(1);
    final l1b = content.level(1);
    expect(l1a.id, 'level_1');
    expect(l1a.wordSet, equals(l1b.wordSet));
    expect(l1a.words.length, greaterThanOrEqualTo(3));

    final l45 = content.level(45);
    expect(l45.id, 'level_45');
    expect(l45.number, 45);
    expect(l45.words.length, greaterThanOrEqualTo(3));

    final afterFirstTwo = GameProgress.initial().copyWith(
      completedLevelIds: {'level_1', 'level_2'},
    );
    expect(resolveCurrentLevel(content, afterFirstTwo).id, 'level_3');
    expect(isLevelUnlocked(content, afterFirstTwo, content.level(3)), isTrue);
    expect(isLevelUnlocked(content, afterFirstTwo, content.level(4)), isFalse);
  });
}
