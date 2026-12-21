import 'package:wow_clone/core/constants/game_constants.dart';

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
    required this.bonusJarCount,
    required this.learnedWords,
    required this.completedDailyDates,
    required this.dailyStreak,
    required this.lastDailyDate,
    required this.soundEnabled,
    required this.hapticsEnabled,
    required this.onboardingSeen,
    required this.toastDurationSeconds,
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

  final int bonusJarCount;
  final Set<String> learnedWords;
  final Set<String> completedDailyDates;
  final int dailyStreak;
  final String? lastDailyDate;

  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool onboardingSeen;
  final int toastDurationSeconds;

  factory GameProgress.initial() {
    return const GameProgress(
      coins: GameConstants.startingCoins,
      completedLevelIds: {},
      foundWordsByLevel: {},
      bonusWordsByLevel: {},
      unlockedCluesByLevel: {},
      revealedCellsByLevel: {},
      letterRevealCountByLevel: {},
      bonusJarCount: 0,
      learnedWords: {},
      completedDailyDates: {},
      dailyStreak: 0,
      lastDailyDate: null,
      soundEnabled: true,
      hapticsEnabled: true,
      onboardingSeen: false,
      toastDurationSeconds: GameConstants.defaultToastSeconds,
    );
  }

  static String cellKey(int row, int col) => '$row,$col';

  bool isLevelCompleted(String levelId) => completedLevelIds.contains(levelId);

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
    int? bonusJarCount,
    Set<String>? learnedWords,
    Set<String>? completedDailyDates,
    int? dailyStreak,
    String? lastDailyDate,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? onboardingSeen,
    int? toastDurationSeconds,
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
      bonusJarCount: bonusJarCount ?? this.bonusJarCount,
      learnedWords: learnedWords ?? this.learnedWords,
      completedDailyDates: completedDailyDates ?? this.completedDailyDates,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      toastDurationSeconds: toastDurationSeconds ?? this.toastDurationSeconds,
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
      'bonusJarCount': bonusJarCount,
      'learnedWords': learnedWords.toList(),
      'completedDailyDates': completedDailyDates.toList(),
      'dailyStreak': dailyStreak,
      'lastDailyDate': lastDailyDate,
      'soundEnabled': soundEnabled,
      'hapticsEnabled': hapticsEnabled,
      'onboardingSeen': onboardingSeen,
      'toastDurationSeconds': toastDurationSeconds,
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
      bonusJarCount: json['bonusJarCount'] as int? ?? 0,
      learnedWords: _toStringSet(json['learnedWords']),
      completedDailyDates: _toStringSet(json['completedDailyDates']),
      dailyStreak: json['dailyStreak'] as int? ?? 0,
      lastDailyDate: json['lastDailyDate'] as String?,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      onboardingSeen: json['onboardingSeen'] as bool? ?? false,
      toastDurationSeconds: ((json['toastDurationSeconds'] as num?)?.toInt() ??
              GameConstants.defaultToastSeconds)
          .clamp(GameConstants.minToastSeconds, GameConstants.maxToastSeconds),
    );
  }

  static Set<String> _toStringSet(dynamic value) {
    if (value is List) {
      return value.map((e) => e.toString()).toSet();
    }
    return {};
  }
}
