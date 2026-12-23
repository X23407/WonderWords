import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/puzzle/substitution_resolver.dart';
import 'package:wow_clone/core/puzzle/word_rules.dart';
import 'package:wow_clone/core/services/audio_service.dart';
import 'package:wow_clone/data/models/game_progress.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';
import 'package:wow_clone/state/providers.dart';

enum SubmitFeedbackKind {
  none,
  foundTarget,
  foundBonus,
  alreadyFound,
  invalid,
}

class SubmitResult {
  const SubmitResult({
    required this.kind,
    required this.word,
    this.levelJustCompleted = false,
    this.rewardEarned = 0,
    this.message = '',
  });

  final SubmitFeedbackKind kind;
  final String word;
  final bool levelJustCompleted;
  final int rewardEarned;
  final String message;
}

class RevealLetterResult {
  const RevealLetterResult({
    required this.success,
    this.letter,
    this.costPaid = 0,
    this.completedWords = const [],
    this.levelJustCompleted = false,
    this.rewardEarned = 0,
    this.message = '',
  });

  final bool success;
  final String? letter;
  final int costPaid;
  final List<String> completedWords;
  final bool levelJustCompleted;
  final int rewardEarned;
  final String message;
}

/// Family parameter distinguishing normal saved play from a fresh Practice Replay
/// session on the same level.
class GameSessionKey {
  const GameSessionKey(this.level, {this.isPractice = false});

  final LevelModel level;
  final bool isPractice;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GameSessionKey &&
          other.level.id == level.id &&
          other.isPractice == isPractice);

  @override
  int get hashCode => Object.hash(level.id, isPractice);
}

class GameSessionState {
  const GameSessionState({
    required this.level,
    required this.isPractice,
    required this.wheelLetters,
    required this.activeWord,
    required this.selectedWordForClue,
    required this.lastWordFound,
    required this.lastBonusWord,
    required this.feedbackKind,
    required this.feedbackNonce,
    required this.shuffleNonce,
    required this.isCompleted,
    required this.lastRewardEarned,
    required this.practiceFoundWords,
    required this.practiceBonusWords,
    required this.practiceRevealedCells,
    required this.practiceUnlockedClues,
    required this.practiceRevealCounts,
  });

  final LevelModel level;
  final bool isPractice;
  final List<String> wheelLetters;
  final String activeWord;
  final String? selectedWordForClue;
  final String? lastWordFound;
  final String? lastBonusWord;
  final SubmitFeedbackKind feedbackKind;
  final int feedbackNonce;
  final int shuffleNonce;
  final bool isCompleted;
  final int lastRewardEarned;

  // Ephemeral session-only state used when [isPractice] is true so saved
  // campaign progress is never overwritten.
  final Set<String> practiceFoundWords;
  final Set<String> practiceBonusWords;
  final Set<String> practiceRevealedCells;
  final Map<String, Set<ClueType>> practiceUnlockedClues;
  final Map<String, int> practiceRevealCounts;

  GameSessionState copyWith({
    LevelModel? level,
    bool? isPractice,
    List<String>? wheelLetters,
    String? activeWord,
    String? selectedWordForClue,
    bool clearSelectedWord = false,
    String? lastWordFound,
    String? lastBonusWord,
    SubmitFeedbackKind? feedbackKind,
    int? feedbackNonce,
    int? shuffleNonce,
    bool? isCompleted,
    int? lastRewardEarned,
    Set<String>? practiceFoundWords,
    Set<String>? practiceBonusWords,
    Set<String>? practiceRevealedCells,
    Map<String, Set<ClueType>>? practiceUnlockedClues,
    Map<String, int>? practiceRevealCounts,
  }) {
    return GameSessionState(
      level: level ?? this.level,
      isPractice: isPractice ?? this.isPractice,
      wheelLetters: wheelLetters ?? this.wheelLetters,
      activeWord: activeWord ?? this.activeWord,
      selectedWordForClue: clearSelectedWord
          ? null
          : (selectedWordForClue ?? this.selectedWordForClue),
      lastWordFound: lastWordFound ?? this.lastWordFound,
      lastBonusWord: lastBonusWord ?? this.lastBonusWord,
      feedbackKind: feedbackKind ?? this.feedbackKind,
      feedbackNonce: feedbackNonce ?? this.feedbackNonce,
      shuffleNonce: shuffleNonce ?? this.shuffleNonce,
      isCompleted: isCompleted ?? this.isCompleted,
      lastRewardEarned: lastRewardEarned ?? this.lastRewardEarned,
      practiceFoundWords: practiceFoundWords ?? this.practiceFoundWords,
      practiceBonusWords: practiceBonusWords ?? this.practiceBonusWords,
      practiceRevealedCells:
          practiceRevealedCells ?? this.practiceRevealedCells,
      practiceUnlockedClues:
          practiceUnlockedClues ?? this.practiceUnlockedClues,
      practiceRevealCounts: practiceRevealCounts ?? this.practiceRevealCounts,
    );
  }
}

class GameSessionController extends Notifier<GameSessionState> {
  GameSessionController(this._key);

  final GameSessionKey _key;
  final Random _random = Random();

  LevelModel get _level => _key.level;
  bool get _isPractice => _key.isPractice;

  @override
  GameSessionState build() {
    final progress = ref.read(progressProvider);
    final dictionary = ref.read(wordDictionaryProvider);
    final bucket2Valid = ref.read(validBonusWordsProvider);
    final bonusMeta = ref.read(bonusWordMetaProvider);
    final activeLevel = _isPractice
        ? _key.level
        : applySavedSubstitutions(
            level: _key.level,
            slotOverrides: progress.substitutionsFor(_key.level.id),
            dictionary: dictionary,
            validBonusWords: bucket2Valid,
            bonusWordMeta: bonusMeta,
          );

    final letters = List<String>.from(activeLevel.letters);
    if (_isPractice && letters.length > 1) {
      letters.shuffle(_random);
    }

    final found = progress.foundWordsFor(activeLevel.id);
    final alreadyDone = _isPractice
        ? false
        : activeLevel.words.every((w) => found.contains(w.word.toUpperCase()));

    return GameSessionState(
      level: activeLevel,
      isPractice: _isPractice,
      wheelLetters: letters,
      activeWord: '',
      selectedWordForClue: null,
      lastWordFound: null,
      lastBonusWord: null,
      feedbackKind: SubmitFeedbackKind.none,
      feedbackNonce: 0,
      shuffleNonce: 0,
      isCompleted: alreadyDone,
      lastRewardEarned: 0,
      practiceFoundWords: const {},
      practiceBonusWords: const {},
      practiceRevealedCells: const {},
      practiceUnlockedClues: const {},
      practiceRevealCounts: const {},
    );
  }

  Set<String> _currentFoundWords() => _isPractice
      ? state.practiceFoundWords
      : ref.read(progressProvider).foundWordsFor(_level.id);

  Set<String> _currentBonusWords() => _isPractice
      ? state.practiceBonusWords
      : ref.read(progressProvider).bonusWordsFor(_level.id);

  Set<String> _currentRevealedCells() => _isPractice
      ? state.practiceRevealedCells
      : ref.read(progressProvider).revealedCellsFor(_level.id);

  Set<ClueType> _currentUnlockedClues(String word) => _isPractice
      ? (state.practiceUnlockedClues[word.toUpperCase()] ?? const {})
      : ref.read(progressProvider).unlockedCluesFor(_level.id, word);

  int _currentRevealCount(String word) => _isPractice
      ? (state.practiceRevealCounts[word.toUpperCase()] ?? 0)
      : ref.read(progressProvider).letterRevealCountFor(_level.id, word);

  void updateActiveWord(String word) {
    state = state.copyWith(activeWord: word.toUpperCase());
  }

  void selectWordForClue(String word) {
    state = state.copyWith(selectedWordForClue: word.toUpperCase());
  }

  void clearSelectedWord() {
    if (state.selectedWordForClue == null) return;
    state = state.copyWith(clearSelectedWord: true);
  }

  /// Selects/toggles an unsolved word when the user taps a board cell.
  void toggleUnsolvedSelection(List<CrosswordWord> cellWords) {
    final found = _currentFoundWords();
    final unsolved = cellWords.where((w) => !found.contains(w.word)).toList();
    if (unsolved.isEmpty) return;

    final current = state.selectedWordForClue;
    if (unsolved.length == 1) {
      final only = unsolved.first.word;
      state = state.copyWith(
        selectedWordForClue: current == only ? null : only,
        clearSelectedWord: current == only,
      );
      return;
    }

    // Intersection cell: toggle between crossing unsolved words.
    final idx = unsolved.indexWhere((w) => w.word == current);
    if (idx == -1) {
      final sorted = List<CrosswordWord>.from(unsolved)
        ..sort((a, b) => b.length.compareTo(a.length));
      state = state.copyWith(selectedWordForClue: sorted.first.word);
    } else {
      final next = unsolved[(idx + 1) % unsolved.length].word;
      state = state.copyWith(selectedWordForClue: next);
    }
  }

  /// Resolves which unsolved word a bubble clue action should target:
  /// 1. If a word is already highlighted and unsolved, use it.
  /// 2. Otherwise pick randomly among unsolved words, NEVER choosing a
  ///    3-letter word while any 4+ letter unsolved word exists.
  ///    If [preferredClueType] is given, prefer words that have that clue.
  CrosswordWord? resolveTargetWord({ClueType? preferredClueType}) {
    final found = _currentFoundWords();
    final unsolved =
        state.level.words.where((w) => !found.contains(w.word)).toList();
    if (unsolved.isEmpty) return null;

    final selected = state.selectedWordForClue;
    if (selected != null) {
      final match = unsolved.where((w) => w.word == selected);
      if (match.isNotEmpty) {
        return match.first;
      }
    }

    var pool = unsolved;
    if (preferredClueType != null) {
      final withClue =
          pool.where((w) => w.meta.hasClue(preferredClueType)).toList();
      if (withClue.isNotEmpty) {
        pool = withClue;
      }
    }

    final longer = pool.where((w) => w.length >= 4).toList();
    final candidates = longer.isNotEmpty ? longer : pool;
    final chosen = candidates[_random.nextInt(candidates.length)];

    // Lock highlight onto the randomly chosen word so follow-up taps stay consistent.
    state = state.copyWith(selectedWordForClue: chosen.word);
    return chosen;
  }

  void shuffleLetters() {
    final next = List<String>.from(state.wheelLetters);
    if (next.length > 1) {
      for (var attempt = 0; attempt < 6; attempt++) {
        next.shuffle(_random);
        var changed = false;
        for (var i = 0; i < next.length; i++) {
          if (next[i] != state.wheelLetters[i]) {
            changed = true;
            break;
          }
        }
        if (changed) break;
      }
    }
    final progress = ref.read(progressProvider);
    ref.read(audioServiceProvider).play(
          SfxEvent.shuffle,
          enabled: progress.soundEnabled,
        );
    ref.read(hapticsServiceProvider).tap(enabled: progress.hapticsEnabled);

    state = state.copyWith(
      wheelLetters: next,
      shuffleNonce: state.shuffleNonce + 1,
    );
  }

  Future<SubmitResult> submitWord(String rawWord) async {
    final word = rawWord.trim().toUpperCase();
    state = state.copyWith(activeWord: '');

    if (word.length < GameConstants.minWordLength) {
      return SubmitResult(kind: SubmitFeedbackKind.none, word: word);
    }

    final progressNotifier = ref.read(progressProvider.notifier);
    final progress = ref.read(progressProvider);
    final audio = ref.read(audioServiceProvider);
    final haptics = ref.read(hapticsServiceProvider);

    final activeLevel = state.level;
    final foundTargets = _currentFoundWords();
    final foundBonus = _currentBonusWords();

    // 1. Target crossword word
    if (activeLevel.wordSet.contains(word)) {
      if (foundTargets.contains(word)) {
        audio.play(SfxEvent.alreadyFound, enabled: progress.soundEnabled);
        haptics.tap(enabled: progress.hapticsEnabled);
        state = state.copyWith(
          feedbackKind: SubmitFeedbackKind.alreadyFound,
          feedbackNonce: state.feedbackNonce + 1,
        );
        return SubmitResult(
          kind: SubmitFeedbackKind.alreadyFound,
          word: word,
          message: 'Already found!',
        );
      }

      Set<String> updatedFound;
      if (_isPractice) {
        updatedFound = Set<String>.from(state.practiceFoundWords)..add(word);
        state = state.copyWith(practiceFoundWords: updatedFound);
      } else {
        await progressNotifier.recordTargetWord(levelId: _level.id, word: word);
        updatedFound = ref.read(progressProvider).foundWordsFor(_level.id);
      }

      final completedNow = activeLevel.words
          .every((w) => updatedFound.contains(w.word.toUpperCase()));

      var reward = 0;
      if (completedNow && !state.isCompleted) {
        if (_isPractice) {
          reward = GameConstants.practiceReplayReward;
          await progressNotifier.addCoins(reward);
        } else {
          reward = await progressNotifier.markLevelCompleted(activeLevel);
        }
        audio.play(SfxEvent.levelComplete, enabled: progress.soundEnabled);
        haptics.celebrate(enabled: progress.hapticsEnabled);
      } else {
        audio.play(SfxEvent.wordFound, enabled: progress.soundEnabled);
        haptics.success(enabled: progress.hapticsEnabled);
      }

      state = state.copyWith(
        lastWordFound: word,
        clearSelectedWord: state.selectedWordForClue == word,
        feedbackKind: SubmitFeedbackKind.foundTarget,
        feedbackNonce: state.feedbackNonce + 1,
        isCompleted: completedNow,
        lastRewardEarned: completedNow ? reward : state.lastRewardEarned,
      );

      return SubmitResult(
        kind: SubmitFeedbackKind.foundTarget,
        word: word,
        levelJustCompleted: completedNow,
        rewardEarned: reward,
        message: 'Awesome!',
      );
    }

    // 2. Valid substitution into an unsolved slot (e.g. ROSE instead of RIDE,
    // or a valid Bucket 2 word like TICK instead of SICK).
    final dictionary = ref.read(wordDictionaryProvider);
    final bucket2Valid = ref.read(validBonusWordsProvider);
    final bonusMeta = ref.read(bonusWordMetaProvider);
    final unlockedMap = <String, Set<ClueType>>{
      for (final w in activeLevel.words) w.word: _currentUnlockedClues(w.word),
    };
    final substitution = SubstitutionResolver.trySubstitute(
      level: activeLevel,
      candidateRaw: word,
      foundWords: foundTargets,
      revealedCells: _currentRevealedCells(),
      unlockedCluesByWord: unlockedMap,
      dictionary: dictionary,
      validBonusWords: bucket2Valid,
      bonusWordMeta: bonusMeta,
    );

    if (substitution != null) {
      final swappedLevel = substitution.updatedLevel;
      final slotUpdates = <String, String>{
        substitution.slotKey: substitution.substitutedWord,
        ...substitution.changedCrossingSlots,
      };

      Set<String> updatedFound;
      if (_isPractice) {
        updatedFound = Set<String>.from(state.practiceFoundWords)..add(word);
        state = state.copyWith(
          level: swappedLevel,
          practiceFoundWords: updatedFound,
        );
      } else {
        await progressNotifier.recordSubstitutions(
          levelId: _level.id,
          slotUpdates: slotUpdates,
        );
        final hasMeaning = dictionary.containsKey(word) ||
            (bonusMeta[word]?.meaning.trim().isNotEmpty ?? false);
        await progressNotifier.recordTargetWord(
          levelId: _level.id,
          word: word,
          addToDictionary: hasMeaning,
        );
        updatedFound = ref.read(progressProvider).foundWordsFor(_level.id);
      }

      final completedNow = swappedLevel.words
          .every((w) => updatedFound.contains(w.word.toUpperCase()));

      var reward = 0;
      if (completedNow && !state.isCompleted) {
        if (_isPractice) {
          reward = GameConstants.practiceReplayReward;
          await progressNotifier.addCoins(reward);
        } else {
          reward = await progressNotifier.markLevelCompleted(swappedLevel);
        }
        audio.play(SfxEvent.levelComplete, enabled: progress.soundEnabled);
        haptics.celebrate(enabled: progress.hapticsEnabled);
      } else {
        audio.play(SfxEvent.wordFound, enabled: progress.soundEnabled);
        haptics.success(enabled: progress.hapticsEnabled);
      }

      state = state.copyWith(
        level: swappedLevel,
        lastWordFound: word,
        clearSelectedWord: state.selectedWordForClue == substitution.originalWord,
        feedbackKind: SubmitFeedbackKind.foundTarget,
        feedbackNonce: state.feedbackNonce + 1,
        isCompleted: completedNow,
        lastRewardEarned: completedNow ? reward : state.lastRewardEarned,
      );

      return SubmitResult(
        kind: SubmitFeedbackKind.foundTarget,
        word: word,
        levelJustCompleted: completedNow,
        rewardEarned: reward,
        message: '$word fits — Nice!',
      );
    }

    // 3. Bonus word (level bonus list, Bucket 1 non-fitting word, or Bucket 2 plain valid word)
    final isKnownBonus = canFormWord(word, activeLevel.letters) &&
        (activeLevel.bonusSet.contains(word) ||
            dictionary.containsKey(word) ||
            bucket2Valid.contains(word));

    if (isKnownBonus) {
      if (foundBonus.contains(word)) {
        audio.play(SfxEvent.alreadyFound, enabled: progress.soundEnabled);
        haptics.tap(enabled: progress.hapticsEnabled);
        state = state.copyWith(
          feedbackKind: SubmitFeedbackKind.alreadyFound,
          feedbackNonce: state.feedbackNonce + 1,
        );
        return SubmitResult(
          kind: SubmitFeedbackKind.alreadyFound,
          word: word,
          message: 'Bonus already found',
        );
      }

      final hasMeaning =
          dictionary.containsKey(word) ||
          (bonusMeta[word]?.meaning.trim().isNotEmpty ?? false);
      if (_isPractice) {
        final nextBonus = Set<String>.from(state.practiceBonusWords)..add(word);
        state = state.copyWith(practiceBonusWords: nextBonus);
      } else {
        // Save to the Learned Dictionary whenever we have a real definition
        // (viewable in Dictionary and when tapping inside the Bonus Words Jar).
        await progressNotifier.recordBonusWord(
          levelId: _level.id,
          word: word,
          addToDictionary: hasMeaning,
        );
      }
      audio.play(SfxEvent.bonusWordFound, enabled: progress.soundEnabled);
      haptics.success(enabled: progress.hapticsEnabled);

      state = state.copyWith(
        lastBonusWord: word,
        feedbackKind: SubmitFeedbackKind.foundBonus,
        feedbackNonce: state.feedbackNonce + 1,
      );
      // Keep the in-game bonus toast crisp and uncluttered; meanings live in
      // the Dictionary and inside the Bonus Words Jar on tap.
      return SubmitResult(
        kind: SubmitFeedbackKind.foundBonus,
        word: word,
        message: _isPractice ? 'Bonus word!' : '+1 Bonus word!',
      );
    }

    // 3. Invalid word
    audio.play(SfxEvent.invalidWord, enabled: progress.soundEnabled);
    haptics.error(enabled: progress.hapticsEnabled);
    state = state.copyWith(
      feedbackKind: SubmitFeedbackKind.invalid,
      feedbackNonce: state.feedbackNonce + 1,
    );
    return SubmitResult(
      kind: SubmitFeedbackKind.invalid,
      word: word,
      message: 'Not in this puzzle',
    );
  }

  Future<bool> unlockSemanticClue({
    required String word,
    required ClueType clueType,
  }) async {
    final upper = word.toUpperCase();
    final progress = ref.read(progressProvider);
    final progressNotifier = ref.read(progressProvider.notifier);

    bool ok;
    if (_isPractice) {
      if (_currentUnlockedClues(upper).contains(clueType)) {
        ok = true;
      } else {
        ok = await progressNotifier.spendCoins(clueType.cost);
        if (ok) {
          final nextMap = Map<String, Set<ClueType>>.from(
            state.practiceUnlockedClues
                .map((k, v) => MapEntry(k, Set<ClueType>.from(v))),
          );
          nextMap.putIfAbsent(upper, () => <ClueType>{}).add(clueType);
          state = state.copyWith(practiceUnlockedClues: nextMap);
        }
      }
    } else {
      ok = await progressNotifier.unlockClue(
        levelId: _level.id,
        word: upper,
        clueType: clueType,
      );
    }

    if (ok) {
      ref.read(audioServiceProvider).play(
            SfxEvent.hintUnlocked,
            enabled: progress.soundEnabled,
          );
      ref.read(hapticsServiceProvider).success(enabled: progress.hapticsEnabled);
      state = state.copyWith(selectedWordForClue: upper);
    } else {
      ref.read(hapticsServiceProvider).error(enabled: progress.hapticsEnabled);
    }
    return ok;
  }

  /// Reveals the next unrevealed cell of [word] using progressive pricing:
  /// 30 coins for the 1st letter revealed on that word, +5 for each next.
  /// Automatically marks any word (including crossing words) as found once
  /// all of its cells are visible.
  Future<RevealLetterResult> revealLetter(String word) async {
    final activeLevel = state.level;
    final upper = word.toUpperCase();
    final matches = activeLevel.words.where((w) => w.word == upper);
    if (matches.isEmpty) {
      return const RevealLetterResult(
        success: false,
        message: 'Word not found in this puzzle.',
      );
    }

    final target = matches.first;
    final progress = ref.read(progressProvider);
    final progressNotifier = ref.read(progressProvider.notifier);
    final foundTargets = _currentFoundWords();

    if (foundTargets.contains(upper)) {
      return const RevealLetterResult(
        success: false,
        message: 'This word is already solved.',
      );
    }

    final revealedCells = _currentRevealedCells();
    final visibleCells = <String>{...revealedCells};
    for (final w in activeLevel.words) {
      if (foundTargets.contains(w.word)) {
        for (final pos in w.cells) {
          visibleCells.add(GameProgress.cellKey(pos.$1, pos.$2));
        }
      }
    }

    (int, int)? nextCell;
    for (final pos in target.cells) {
      if (!visibleCells.contains(GameProgress.cellKey(pos.$1, pos.$2))) {
        nextCell = pos;
        break;
      }
    }

    if (nextCell == null) {
      return const RevealLetterResult(
        success: false,
        message: 'All letters for this word are already revealed.',
      );
    }

    final alreadyCount = _currentRevealCount(upper);
    final cost = GameConstants.letterRevealCost(alreadyCount);

    if (progress.coins < cost) {
      ref.read(hapticsServiceProvider).error(enabled: progress.hapticsEnabled);
      return RevealLetterResult(
        success: false,
        message: 'Need $cost coins! Find bonus words or finish a puzzle.',
      );
    }

    final cellKey = GameProgress.cellKey(nextCell.$1, nextCell.$2);
    if (_isPractice) {
      final paid = await progressNotifier.spendCoins(cost);
      if (!paid) {
        return const RevealLetterResult(
          success: false,
          message: 'Not enough coins.',
        );
      }
      final nextRevealed = Set<String>.from(state.practiceRevealedCells)
        ..add(cellKey);
      final nextCounts = Map<String, int>.from(state.practiceRevealCounts);
      nextCounts[upper] = (nextCounts[upper] ?? 0) + 1;
      state = state.copyWith(
        practiceRevealedCells: nextRevealed,
        practiceRevealCounts: nextCounts,
      );
    } else {
      final ok = await progressNotifier.revealLetterCell(
        levelId: _level.id,
        word: upper,
        row: nextCell.$1,
        col: nextCell.$2,
        cost: cost,
      );
      if (!ok) {
        return const RevealLetterResult(
          success: false,
          message: 'Not enough coins.',
        );
      }
    }

    final letter = target.charAt(nextCell.$1, nextCell.$2);
    visibleCells.add(cellKey);

    final completedWords = <String>[];
    final nextPracticeFound = Set<String>.from(state.practiceFoundWords);
    for (final w in activeLevel.words) {
      if (foundTargets.contains(w.word)) continue;
      final allVisible = w.cells.every(
        (pos) => visibleCells.contains(GameProgress.cellKey(pos.$1, pos.$2)),
      );
      if (allVisible) {
        if (_isPractice) {
          nextPracticeFound.add(w.word);
        } else {
          await progressNotifier.recordTargetWord(
            levelId: _level.id,
            word: w.word,
          );
        }
        completedWords.add(w.word);
      }
    }

    if (_isPractice && completedWords.isNotEmpty) {
      state = state.copyWith(practiceFoundWords: nextPracticeFound);
    }

    final updatedFound = _currentFoundWords();
    final completedNow = activeLevel.words
        .every((w) => updatedFound.contains(w.word.toUpperCase()));

    var reward = 0;
    final audio = ref.read(audioServiceProvider);
    final haptics = ref.read(hapticsServiceProvider);

    if (completedNow && !state.isCompleted) {
      if (_isPractice) {
        reward = GameConstants.practiceReplayReward;
        await progressNotifier.addCoins(reward);
      } else {
        reward = await progressNotifier.markLevelCompleted(activeLevel);
      }
      audio.play(SfxEvent.levelComplete, enabled: progress.soundEnabled);
      haptics.celebrate(enabled: progress.hapticsEnabled);
    } else if (completedWords.isNotEmpty) {
      audio.play(SfxEvent.wordFound, enabled: progress.soundEnabled);
      haptics.success(enabled: progress.hapticsEnabled);
    } else {
      audio.play(SfxEvent.letterReveal, enabled: progress.soundEnabled);
      haptics.success(enabled: progress.hapticsEnabled);
    }

    final targetSolved = completedWords.contains(upper);
    state = state.copyWith(
      selectedWordForClue: targetSolved ? null : upper,
      clearSelectedWord: targetSolved,
      lastWordFound:
          completedWords.isNotEmpty ? completedWords.last : state.lastWordFound,
      isCompleted: completedNow,
      lastRewardEarned: completedNow ? reward : state.lastRewardEarned,
    );

    return RevealLetterResult(
      success: true,
      letter: letter,
      costPaid: cost,
      completedWords: completedWords,
      levelJustCompleted: completedNow,
      rewardEarned: reward,
      message: '',
    );
  }
}

final gameSessionProvider = NotifierProvider.autoDispose
    .family<GameSessionController, GameSessionState, GameSessionKey>(
  GameSessionController.new,
);
