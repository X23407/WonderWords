import 'package:wow_clone/core/constants/game_constants.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';

/// Persisted snapshot of all local player state (zero network/tracking).
class GameProgress {
  const GameProgress({
    required this.coins,
    required this.completedLevelIds,
    required this.foundWordsByLevel,
    required this.bonusWordsByLevel,
    required this.unlockedCluesByLevel,
    required this.revealedCellsByLevel,
    required this.letterRevealCountByLevel,
    required this.substitutedWordsByLevel,
    required this.bonusJarCount,
    required this.learnedWords,
    required this.completedDailyDates,
    required this.recentReplayLevelIds,
    required this.dailyStreak,
    required this.lastDailyDate,
    required this.soundEnabled,
    required this.hapticsEnabled,
    required this.onboardingSeen,
    required this.toastDurationSeconds,
    this.endlessNoHintStreak = 0,
    this.bestEndlessNoHintStreak = 0,
  });

  final int coins;
  final Set<String> completedLevelIds;
  final Map<String, Set<String>> foundWordsByLevel;
  final Map<String, Set<String>> bonusWordsByLevel;

  /// levelId -> word -> set of ClueType.name unlocked by player
  final Map<String, Map<String, Set<String>>> unlockedCluesByLevel;

  /// levelId -> set of grid cell keys formatted as "row,col"
  final Map<String, Set<String>> revealedCellsByLevel;

  /// levelId -> word -> number of letter reveals purchased for that word
  final Map<String, Map<String, int>> letterRevealCountByLevel;

  /// levelId -> slotKey ("row,col,direction") -> substituted word
  final Map<String, Map<String, String>> substitutedWordsByLevel;

  final int bonusJarCount;
  final Set<String> learnedWords;
  final Set<String> completedDailyDates;

  /// Most recent practice-replayed level IDs (oldest first, newest last; max 7).
  final List<String> recentReplayLevelIds;

  final int dailyStreak;
  final String? lastDailyDate;

  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool onboardingSeen;
  final int toastDurationSeconds;
  final int endlessNoHintStreak;
  final int bestEndlessNoHintStreak;

  factory GameProgress.initial() {
    return const GameProgress(
      coins: GameConstants.startingCoins,
      completedLevelIds: {},
      foundWordsByLevel: {},
      bonusWordsByLevel: {},
      unlockedCluesByLevel: {},
      revealedCellsByLevel: {},
      letterRevealCountByLevel: {},
      substitutedWordsByLevel: {},
      bonusJarCount: 0,
      learnedWords: {},
      completedDailyDates: {},
      recentReplayLevelIds: [],
      dailyStreak: 0,
      lastDailyDate: null,
      soundEnabled: true,
      hapticsEnabled: true,
      onboardingSeen: false,
      toastDurationSeconds: GameConstants.defaultToastSeconds,
      endlessNoHintStreak: 0,
      bestEndlessNoHintStreak: 0,
    );
  }

  static String cellKey(int row, int col) => '$row,$col';

  bool isLevelCompleted(String levelId) => completedLevelIds.contains(levelId);

  bool get isEndlessUnlocked =>
      completedLevelIds.contains('level_${WonderPalette.campaignLevelCount}') ||
      endlessLevelsCleared > 0;

  int get endlessLevelsCleared {
    var count = 0;
    for (final id in completedLevelIds) {
      if (!id.startsWith('level_')) continue;
      final n = int.tryParse(id.substring(6));
      if (n != null && n > WonderPalette.campaignLevelCount) count++;
    }
    return count;
  }

  bool usedAnyHintOn(String levelId) {
    final clues = unlockedCluesByLevel[levelId];
    if (clues != null && clues.values.any((s) => s.isNotEmpty)) return true;
    final revealed = revealedCellsByLevel[levelId];
    if (revealed != null && revealed.isNotEmpty) return true;
    final counts = letterRevealCountByLevel[levelId];
    if (counts != null && counts.values.any((c) => c > 0)) return true;
    return false;
  }

  Set<String> foundWordsFor(String levelId) =>
      foundWordsByLevel[levelId] ?? const {};

  Set<String> bonusWordsFor(String levelId) =>
      bonusWordsByLevel[levelId] ?? const {};

  Set<ClueType> unlockedCluesFor(String levelId, String word) {
    final names = unlockedCluesByLevel[levelId]?[word.toUpperCase()] ?? const {};
    return ClueType.values.where((t) => names.contains(t.name)).toSet();
  }

  Set<String> revealedCellsFor(String levelId) =>
      revealedCellsByLevel[levelId] ?? const {};

  int letterRevealCountFor(String levelId, String word) =>
      letterRevealCountByLevel[levelId]?[word.toUpperCase()] ?? 0;

  Map<String, String> substitutionsFor(String levelId) =>
      substitutedWordsByLevel[levelId] ?? const {};

  bool get canCollectBonusJar =>
      bonusJarCount >= GameConstants.bonusJarThreshold;

  GameProgress copyWith({
    int? coins,
    Set<String>? completedLevelIds,
    Map<String, Set<String>>? foundWordsByLevel,
    Map<String, Set<String>>? bonusWordsByLevel,
    Map<String, Map<String, Set<String>>>? unlockedCluesByLevel,
    Map<String, Set<String>>? revealedCellsByLevel,
    Map<String, Map<String, int>>? letterRevealCountByLevel,
    Map<String, Map<String, String>>? substitutedWordsByLevel,
    int? bonusJarCount,
    Set<String>? learnedWords,
    Set<String>? completedDailyDates,
    List<String>? recentReplayLevelIds,
    int? dailyStreak,
    String? lastDailyDate,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? onboardingSeen,
    int? toastDurationSeconds,
    int? endlessNoHintStreak,
    int? bestEndlessNoHintStreak,
  }) {
    return GameProgress(
      coins: coins ?? this.coins,
      completedLevelIds: completedLevelIds ?? this.completedLevelIds,
      foundWordsByLevel: foundWordsByLevel ?? this.foundWordsByLevel,
      bonusWordsByLevel: bonusWordsByLevel ?? this.bonusWordsByLevel,
      unlockedCluesByLevel: unlockedCluesByLevel ?? this.unlockedCluesByLevel,
      revealedCellsByLevel: revealedCellsByLevel ?? this.revealedCellsByLevel,
      letterRevealCountByLevel:
          letterRevealCountByLevel ?? this.letterRevealCountByLevel,
      substitutedWordsByLevel:
          substitutedWordsByLevel ?? this.substitutedWordsByLevel,
      bonusJarCount: bonusJarCount ?? this.bonusJarCount,
      learnedWords: learnedWords ?? this.learnedWords,
      completedDailyDates: completedDailyDates ?? this.completedDailyDates,
      recentReplayLevelIds: recentReplayLevelIds ?? this.recentReplayLevelIds,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      toastDurationSeconds: toastDurationSeconds ?? this.toastDurationSeconds,
      endlessNoHintStreak: endlessNoHintStreak ?? this.endlessNoHintStreak,
      bestEndlessNoHintStreak:
          bestEndlessNoHintStreak ?? this.bestEndlessNoHintStreak,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'coins': coins,
      'completedLevelIds': completedLevelIds.toList(),
      'foundWordsByLevel': {
        for (final e in foundWordsByLevel.entries) e.key: e.value.toList(),
      },
      'bonusWordsByLevel': {
        for (final e in bonusWordsByLevel.entries) e.key: e.value.toList(),
      },
      'unlockedCluesByLevel': {
        for (final lv in unlockedCluesByLevel.entries)
          lv.key: {
            for (final w in lv.value.entries) w.key: w.value.toList(),
          },
      },
      'revealedCellsByLevel': {
        for (final e in revealedCellsByLevel.entries) e.key: e.value.toList(),
      },
      'letterRevealCountByLevel': {
        for (final lv in letterRevealCountByLevel.entries)
          lv.key: Map<String, int>.from(lv.value),
      },
      'substitutedWordsByLevel': {
        for (final lv in substitutedWordsByLevel.entries)
          lv.key: Map<String, String>.from(lv.value),
      },
      'bonusJarCount': bonusJarCount,
      'learnedWords': learnedWords.toList(),
      'completedDailyDates': completedDailyDates.toList(),
      'recentReplayLevelIds': recentReplayLevelIds,
      'dailyStreak': dailyStreak,
      'lastDailyDate': lastDailyDate,
      'soundEnabled': soundEnabled,
      'hapticsEnabled': hapticsEnabled,
      'onboardingSeen': onboardingSeen,
      'toastDurationSeconds': toastDurationSeconds,
      'endlessNoHintStreak': endlessNoHintStreak,
      'bestEndlessNoHintStreak': bestEndlessNoHintStreak,
    };
  }

  factory GameProgress.fromJson(Map<String, dynamic> json) {
    final foundRaw = json['foundWordsByLevel'] as Map<String, dynamic>? ?? {};
    final bonusRaw = json['bonusWordsByLevel'] as Map<String, dynamic>? ?? {};
    final cluesRaw = json['unlockedCluesByLevel'] as Map<String, dynamic>? ?? {};
    final revealedRaw =
        json['revealedCellsByLevel'] as Map<String, dynamic>? ?? {};
    final revealCountRaw =
        json['letterRevealCountByLevel'] as Map<String, dynamic>? ?? {};
    final substitutedRaw =
        json['substitutedWordsByLevel'] as Map<String, dynamic>? ?? {};

    return GameProgress(
      coins: json['coins'] as int? ?? GameConstants.startingCoins,
      completedLevelIds: _toStringSet(json['completedLevelIds']),
      foundWordsByLevel: {
        for (final e in foundRaw.entries) e.key: _toStringSet(e.value),
      },
      bonusWordsByLevel: {
        for (final e in bonusRaw.entries) e.key: _toStringSet(e.value),
      },
      unlockedCluesByLevel: {
        for (final lv in cluesRaw.entries)
          lv.key: {
            for (final w in (lv.value as Map<String, dynamic>).entries)
              w.key: _toStringSet(w.value),
          },
      },
      revealedCellsByLevel: {
        for (final e in revealedRaw.entries) e.key: _toStringSet(e.value),
      },
      letterRevealCountByLevel: {
        for (final lv in revealCountRaw.entries)
          lv.key: {
            for (final w in (lv.value as Map<String, dynamic>).entries)
              w.key: (w.value as num).toInt(),
          },
      },
      substitutedWordsByLevel: {
        for (final lv in substitutedRaw.entries)
          lv.key: {
            for (final w in (lv.value as Map<String, dynamic>).entries)
              w.key: w.value.toString().toUpperCase(),
          },
      },
      bonusJarCount: json['bonusJarCount'] as int? ?? 0,
      learnedWords: _toStringSet(json['learnedWords']),
      completedDailyDates: _toStringSet(json['completedDailyDates']),
      recentReplayLevelIds: (json['recentReplayLevelIds'] as List<dynamic>? ??
              const [])
          .map((e) => e.toString())
          .toList(),
      dailyStreak: json['dailyStreak'] as int? ?? 0,
      lastDailyDate: json['lastDailyDate'] as String?,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      onboardingSeen: json['onboardingSeen'] as bool? ?? false,
      toastDurationSeconds: ((json['toastDurationSeconds'] as num?)?.toInt() ??
              GameConstants.defaultToastSeconds)
          .clamp(GameConstants.minToastSeconds, GameConstants.maxToastSeconds),
      endlessNoHintStreak: (json['endlessNoHintStreak'] as num?)?.toInt() ?? 0,
      bestEndlessNoHintStreak:
          (json['bestEndlessNoHintStreak'] as num?)?.toInt() ?? 0,
    );
  }

  static Set<String> _toStringSet(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).toSet();
    }
    return {};
  }
}
