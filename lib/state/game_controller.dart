import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wow_clone/core/constants/game_constants.dart';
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

class GameSessionState {
  const GameSessionState({
    required this.level,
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
  });

  final LevelModel level;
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

  GameSessionState copyWith({
    LevelModel? level,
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
  }) {
    return GameSessionState(
      level: level ?? this.level,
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
    );
  }
}

class GameSessionController extends Notifier<GameSessionState> {
  GameSessionController(this._level);

  final LevelModel _level;
  final Random _random = Random();

  @override
  GameSessionState build() {
    final progress = ref.read(progressProvider);
    final found = progress.foundWordsFor(_level.id);
    final alreadyDone =
        _level.words.every((w) => found.contains(w.word.toUpperCase()));

    return GameSessionState(
      level: _level,
      wheelLetters: List<String>.from(_level.letters),
      activeWord: '',
      selectedWordForClue: null,
      lastWordFound: null,
      lastBonusWord: null,
      feedbackKind: SubmitFeedbackKind.none,
      feedbackNonce: 0,
      shuffleNonce: 0,
      isCompleted: alreadyDone,
      lastRewardEarned: 0,
    );
  }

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
    final found = ref.read(progressProvider).foundWordsFor(_level.id);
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
      // Prefer longer word on first tap of a crossing cell.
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
    final found = ref.read(progressProvider).foundWordsFor(_level.id);
    final unsolved =
        _level.words.where((w) => !found.contains(w.word)).toList();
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
      // Ensure shuffle actually changes the order when possible.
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

    final foundTargets = progress.foundWordsFor(_level.id);
    final foundBonus = progress.bonusWordsFor(_level.id);

    // 1. Target crossword word
    if (_level.wordSet.contains(word)) {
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

      await progressNotifier.recordTargetWord(levelId: _level.id, word: word);

      final updatedFound = ref.read(progressProvider).foundWordsFor(_level.id);
      final completedNow =
          _level.words.every((w) => updatedFound.contains(w.word.toUpperCase()));

      var reward = 0;
      if (completedNow && !state.isCompleted) {
        reward = await progressNotifier.markLevelCompleted(_level);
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

    // 2. Bonus word
    if (_level.bonusSet.contains(word)) {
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
          message: 'Bonus already saved',
        );
      }

      await progressNotifier.recordBonusWord(levelId: _level.id, word: word);
      audio.play(SfxEvent.bonusWordFound, enabled: progress.soundEnabled);
      haptics.success(enabled: progress.hapticsEnabled);

      state = state.copyWith(
        lastBonusWord: word,
        feedbackKind: SubmitFeedbackKind.foundBonus,
        feedbackNonce: state.feedbackNonce + 1,
      );
      return SubmitResult(
        kind: SubmitFeedbackKind.foundBonus,
        word: word,
        message: '+1 Bonus word!',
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
    final progress = ref.read(progressProvider);
    final ok = await ref.read(progressProvider.notifier).unlockClue(
          levelId: _level.id,
          word: word,
          clueType: clueType,
        );
    if (ok) {
      ref.read(audioServiceProvider).play(
            SfxEvent.hintUnlocked,
            enabled: progress.soundEnabled,
          );
      ref.read(hapticsServiceProvider).success(enabled: progress.hapticsEnabled);
      state = state.copyWith(selectedWordForClue: word.toUpperCase());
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
    final upper = word.toUpperCase();
    final matches = _level.words.where((w) => w.word == upper);
    if (matches.isEmpty) {
      return const RevealLetterResult(
        success: false,
        message: 'Word not found in this puzzle.',
      );
    }

    final target = matches.first;
    final progress = ref.read(progressProvider);
    final progressNotifier = ref.read(progressProvider.notifier);
    final foundTargets = progress.foundWordsFor(_level.id);

    if (foundTargets.contains(upper)) {
      return const RevealLetterResult(
        success: false,
        message: 'This word is already solved.',
      );
    }

    final revealedCells = progress.revealedCellsFor(_level.id);
    final visibleCells = <String>{...revealedCells};
    for (final w in _level.words) {
      if (foundTargets.contains(w.word)) {
        for (final pos in w.cells) {
          visibleCells.add(GameProgress.cellKey(pos.$1, pos.$2));
        }
      }
    }

    // Pick the first unrevealed cell in reading order (left-to-right / top-to-bottom).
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

    final alreadyCount = progress.letterRevealCountFor(_level.id, upper);
    final cost = GameConstants.letterRevealCost(alreadyCount);

    if (progress.coins < cost) {
      ref.read(hapticsServiceProvider).error(enabled: progress.hapticsEnabled);
      return RevealLetterResult(
        success: false,
        message:
            'Need $cost coins! Find bonus words or finish a puzzle.',
      );
    }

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

    final letter = target.charAt(nextCell.$1, nextCell.$2);
    visibleCells.add(GameProgress.cellKey(nextCell.$1, nextCell.$2));

    // Check if revealing this cell finished the target word or any crossing word.
    final completedWords = <String>[];
    for (final w in _level.words) {
      if (foundTargets.contains(w.word)) continue;
      final allVisible = w.cells.every(
        (pos) => visibleCells.contains(GameProgress.cellKey(pos.$1, pos.$2)),
      );
      if (allVisible) {
        await progressNotifier.recordTargetWord(
          levelId: _level.id,
          word: w.word,
        );
        completedWords.add(w.word);
      }
    }

    final updatedFound = ref.read(progressProvider).foundWordsFor(_level.id);
    final completedNow =
        _level.words.every((w) => updatedFound.contains(w.word.toUpperCase()));

    var reward = 0;
    final audio = ref.read(audioServiceProvider);
    final haptics = ref.read(hapticsServiceProvider);

    if (completedNow && !state.isCompleted) {
      reward = await progressNotifier.markLevelCompleted(_level);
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

    final nextCost = GameConstants.letterRevealCost(alreadyCount + 1);
    final msg = completedWords.isNotEmpty
        ? 'Revealed "$letter" and solved ${completedWords.join(', ')}!'
        : 'Revealed "$letter" for $cost coins! Next letter: $nextCost coins.';

    return RevealLetterResult(
      success: true,
      letter: letter,
      costPaid: cost,
      completedWords: completedWords,
      levelJustCompleted: completedNow,
      rewardEarned: reward,
      message: msg,
    );
  }
}

final gameSessionProvider = NotifierProvider.autoDispose
    .family<GameSessionController, GameSessionState, LevelModel>(
  GameSessionController.new,
);
