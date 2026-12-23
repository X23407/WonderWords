import 'package:wow_clone/core/constants/game_constants.dart';

class WordMeta {
  const WordMeta({
    required this.word,
    required this.meaning,
    required this.synonyms,
    required this.antonyms,
    required this.example,
    this.difficulty = 1,
    this.tags = const ['general'],
  });

  final String word;
  final String meaning;
  final List<String> synonyms;
  final List<String> antonyms;
  final String example;
  final int difficulty;
  final List<String> tags;

  bool hasClue(ClueType type) {
    switch (type) {
      case ClueType.meaning:
        return meaning.trim().isNotEmpty;
      case ClueType.synonym:
        return synonyms.isNotEmpty;
      case ClueType.antonym:
        return antonyms.isNotEmpty;
      case ClueType.example:
        return example.trim().isNotEmpty;
    }
  }

  /// Returns a semantic clue text WITHOUT revealing the target word directly.
  String? clueText(ClueType type) {
    switch (type) {
      case ClueType.meaning:
        return meaning.isEmpty ? null : meaning;
      case ClueType.synonym:
        return synonyms.isEmpty ? null : synonyms.join(', ');
      case ClueType.antonym:
        return antonyms.isEmpty ? null : antonyms.join(', ');
      case ClueType.example:
        return example.isEmpty ? null : example;
    }
  }

  /// Lightweight entry for valid Bucket 2 bonus words (meaning included when
  /// available, no rich clue metadata for puzzle generation).
  factory WordMeta.plain(String word, {String meaning = ''}) {
    return WordMeta(
      word: word.toUpperCase(),
      meaning: meaning,
      synonyms: const [],
      antonyms: const [],
      example: '',
    );
  }

  factory WordMeta.fromJson(String word, Map<String, dynamic> json) {
    return WordMeta(
      word: word.toUpperCase(),
      meaning: json['meaning'] as String? ?? '',
      synonyms: (json['synonyms'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      antonyms: (json['antonyms'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      example: json['example'] as String? ?? '',
      difficulty: (json['difficulty'] as num?)?.toInt() ?? 1,
      tags: (json['tags'] as List<dynamic>? ?? const ['general'])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

enum WordDirection {
  horizontal,
  vertical;

  static WordDirection fromString(String value) {
    return value == 'vertical' ? WordDirection.vertical : WordDirection.horizontal;
  }
}

class CrosswordWord {
  const CrosswordWord({
    required this.word,
    required this.row,
    required this.col,
    required this.direction,
    required this.meta,
  });

  final String word;
  final int row;
  final int col;
  final WordDirection direction;
  final WordMeta meta;

  int get length => word.length;

  List<(int, int)> get cells {
    final result = <(int, int)>[];
    for (var i = 0; i < word.length; i++) {
      final r = row + (direction == WordDirection.vertical ? i : 0);
      final c = col + (direction == WordDirection.horizontal ? i : 0);
      result.add((r, c));
    }
    return result;
  }

  String charAt(int r, int c) {
    final idx = direction == WordDirection.horizontal ? c - col : r - row;
    return word[idx];
  }

  factory CrosswordWord.fromJson(Map<String, dynamic> json) {
    final word = (json['word'] as String).toUpperCase();
    return CrosswordWord(
      word: word,
      row: json['row'] as int,
      col: json['col'] as int,
      direction: WordDirection.fromString(json['direction'] as String),
      meta: WordMeta.fromJson(word, json),
    );
  }
}
