import 'package:wow_clone/core/puzzle/level_profile.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class LevelModel {
  const LevelModel({
    required this.id,
    required this.number,
    required this.title,
    required this.wonderId,
    required this.wonderTitle,
    required this.palette,
    required this.letters,
    required this.rows,
    required this.cols,
    required this.words,
    required this.bonusWords,
    this.isDaily = false,
  });

  final String id;
  final int number;
  final String title;
  final String wonderId;
  final String wonderTitle;
  final WonderPalette palette;
  final List<String> letters;
  final int rows;
  final int cols;
  final List<CrosswordWord> words;
  final List<String> bonusWords;
  final bool isDaily;

  Set<String> get wordSet => words.map((w) => w.word).toSet();
  Set<String> get bonusSet => bonusWords.map((w) => w.toUpperCase()).toSet();

  factory LevelModel.fromDailyJson(
    Map<String, dynamic> json, {
    required String dateKey,
  }) {
    return LevelModel(
      id: 'daily_$dateKey',
      number: 0,
      title: json['title'] as String? ?? 'Daily Puzzle',
      wonderId: 'daily',
      wonderTitle: 'Daily Puzzle',
      palette: WonderPalette.defaultDaily,
      letters: (json['letters'] as List<dynamic>)
          .map((e) => e.toString().toUpperCase())
          .toList(),
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      words: (json['words'] as List<dynamic>)
          .map((e) => CrosswordWord.fromJson(e as Map<String, dynamic>))
          .toList(),
      bonusWords: (json['bonusWords'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().toUpperCase())
          .toList(),
      isDaily: true,
    );
  }
}

class GameContent {
  GameContent({
    required this.dailyTemplates,
    required Map<String, WordMeta> bucket1Words,
    this.validBonusWords = const {},
    this.bonusWordMeta = const {},
  }) : _cachedPuzzleWords = _mergePuzzleWords(
          bucket1Words: bucket1Words,
          dailyTemplates: dailyTemplates,
        );

  final List<Map<String, dynamic>> dailyTemplates;

  /// Bucket 2: large set of valid English words accepted as Bonus words (and
  /// safe slot substitutions when they do not break existing board state).
  final Set<String> validBonusWords;

  /// Offline rich metadata for Bucket 2 words (meaning, synonyms, antonyms,
  /// example) — used for Dictionary & Bonus Jar lookup, NOT level generation.
  final Map<String, WordMeta> bonusWordMeta;

  /// Cached O(1) lookup map combining Bucket 1 + daily metadata.
  final Map<String, WordMeta> _cachedPuzzleWords;

  /// In-memory cache of deterministically generated campaign levels (1..∞).
  /// Built sequentially so word-reuse tracking and the 7-level cooldown window
  /// remain 100% deterministic for every level number.
  final Map<int, LevelModel> _levelCache = {};
  final Set<String> _usedTargetWords = {};
  int _highestGeneratedLevel = 0;

  /// Read-only lookup for already-generated level word counts so scrolling
  /// lists never trigger puzzle generation on the UI thread.
  int? cachedWordCount(int levelNumber) => _levelCache[levelNumber]?.words.length;

  /// Returns the deterministic generated level for [levelNumber] (1..∞).
  LevelModel level(int levelNumber) {
    final lv = levelNumber < 1 ? 1 : levelNumber;
    final existing = _levelCache[lv];
    if (existing != null) return existing;

    for (var n = _highestGeneratedLevel + 1; n <= lv; n++) {
      final recentWords = <String>{};
      final start = n - LevelGenerator.noRepeatRecentLevels;
      for (var prev = start < 1 ? 1 : start; prev < n; prev++) {
        final prevLevel = _levelCache[prev];
        if (prevLevel != null) {
          recentWords.addAll(prevLevel.wordSet);
        }
      }

      final built = LevelGenerator.buildLevel(
        levelNumber: n,
        dictionary: _cachedPuzzleWords,
        usedWords: _usedTargetWords,
        recentWords: recentWords,
      );
      _levelCache[n] = built;
      _usedTargetWords.addAll(built.wordSet);
      _highestGeneratedLevel = n;
    }

    return _levelCache[lv]!;
  }

  LevelModel? findLevelById(String id) {
    if (id.startsWith('level_')) {
      final num = int.tryParse(id.replaceFirst('level_', ''));
      if (num != null && num >= 1) {
        return level(num);
      }
    }
    return null;
  }

  LevelModel dailyPuzzleForDate(DateTime date, String dateKey) {
    final utcMidnight = DateTime.utc(date.year, date.month, date.day);
    final epoch = DateTime.utc(2026, 1, 1);
    final idx =
        utcMidnight.difference(epoch).inDays.abs() % dailyTemplates.length;
    return LevelModel.fromDailyJson(dailyTemplates[idx], dateKey: dateKey);
  }

  /// O(1) cached metadata lookup across Bucket 1 rich words and Bucket 2
  /// definitions (for Dictionary & Bonus Jar lookups).
  WordMeta? findMeta(String word) {
    final upper = word.toUpperCase();
    return _cachedPuzzleWords[upper] ?? bonusWordMeta[upper];
  }

  /// Bucket 1 rich dictionary usable by [CrosswordGenerator] and [SubstitutionResolver].
  Map<String, WordMeta> buildFullDictionary() => _cachedPuzzleWords;

  static Map<String, WordMeta> _mergePuzzleWords({
    required Map<String, WordMeta> bucket1Words,
    required List<Map<String, dynamic>> dailyTemplates,
  }) {
    final out = <String, WordMeta>{...bucket1Words};
    for (final tpl in dailyTemplates) {
      final rawWords = tpl['words'] as List<dynamic>? ?? const [];
      for (final raw in rawWords) {
        final map = raw as Map<String, dynamic>;
        final key = (map['word'] as String).toUpperCase();
        out.putIfAbsent(key, () => WordMeta.fromJson(key, map));
      }
    }
    return out;
  }
}
