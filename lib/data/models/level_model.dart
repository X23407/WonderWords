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

  factory LevelModel.fromCampaignJson({
    required Map<String, dynamic> json,
    required String wonderId,
    required String wonderTitle,
    required WonderPalette palette,
  }) {
    final number = json['number'] as int;
    return LevelModel(
      id: json['id'] as String,
      number: number,
      title: 'Level $number',
      wonderId: wonderId,
      wonderTitle: wonderTitle,
      palette: palette,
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
    );
  }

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

class WonderModel {
  const WonderModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.levels,
  });

  final String id;
  final String title;
  final String subtitle;
  final WonderPalette palette;
  final List<LevelModel> levels;

  factory WonderModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final title = json['title'] as String;
    final palette = WonderPalette.fromJson(json['theme'] as Map<String, dynamic>);
    final levels = (json['levels'] as List<dynamic>)
        .map(
          (e) => LevelModel.fromCampaignJson(
            json: e as Map<String, dynamic>,
            wonderId: id,
            wonderTitle: title,
            palette: palette,
          ),
        )
        .toList();

    return WonderModel(
      id: id,
      title: title,
      subtitle: json['subtitle'] as String? ?? '',
      palette: palette,
      levels: levels,
    );
  }
}

class GameContent {
  const GameContent({
    required this.wonders,
    required this.dailyTemplates,
    required this.bonusDictionary,
  });

  final List<WonderModel> wonders;
  final List<Map<String, dynamic>> dailyTemplates;
  final Map<String, WordMeta> bonusDictionary;

  List<LevelModel> get allCampaignLevels =>
      wonders.expand((w) => w.levels).toList();

  LevelModel? findLevelById(String id) {
    for (final level in allCampaignLevels) {
      if (level.id == id) return level;
    }
    return null;
  }

  LevelModel dailyPuzzleForDate(DateTime date, String dateKey) {
    final utcMidnight = DateTime.utc(date.year, date.month, date.day);
    final epoch = DateTime.utc(2026, 1, 1);
    final idx = utcMidnight.difference(epoch).inDays.abs() % dailyTemplates.length;
    return LevelModel.fromDailyJson(dailyTemplates[idx], dateKey: dateKey);
  }

  WordMeta? findMeta(String word) {
    final upper = word.toUpperCase();
    for (final level in allCampaignLevels) {
      for (final w in level.words) {
        if (w.word == upper) return w.meta;
      }
    }
    return bonusDictionary[upper];
  }
}
