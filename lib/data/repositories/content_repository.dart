import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class ContentRepository {
  const ContentRepository();

  Future<GameContent> loadAll() async {
    final rawFiles = await Future.wait<String>([
      rootBundle.loadString('assets/data/daily_puzzles.json'),
      rootBundle.loadString('assets/data/bucket1_puzzle_words.json'),
      rootBundle.loadString('assets/data/bucket2_valid_words.txt'),
    ]);

    final dailyJson = jsonDecode(rawFiles[0]) as Map<String, dynamic>;
    final bucket1Json = jsonDecode(rawFiles[1]) as Map<String, dynamic>;
    final bucket2Raw = rawFiles[2];

    final dailyTemplates = (dailyJson['puzzles'] as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .toList();

    final bucket1Raw = bucket1Json['words'] as Map<String, dynamic>? ?? {};
    final bucket1Words = <String, WordMeta>{
      for (final entry in bucket1Raw.entries)
        entry.key.toUpperCase(): WordMeta.fromJson(
          entry.key,
          entry.value as Map<String, dynamic>,
        ),
    };

    final validBonusWords = <String>{};
    final bonusWordMeta = <String, WordMeta>{};
    for (final line in const LineSplitter().convert(bucket2Raw)) {
      if (line.isEmpty) continue;
      final parts = line.split('\t');
      final w = parts[0].trim().toUpperCase();
      if (w.isEmpty) continue;
      validBonusWords.add(w);
      final meaning = parts.length > 1 ? parts[1].trim() : '';
      final synonyms = parts.length > 2 && parts[2].trim().isNotEmpty
          ? parts[2].split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
          : const <String>[];
      final antonyms = parts.length > 3 && parts[3].trim().isNotEmpty
          ? parts[3].split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList()
          : const <String>[];
      final example = parts.length > 4 ? parts[4].trim() : '';
      if (meaning.isNotEmpty ||
          synonyms.isNotEmpty ||
          antonyms.isNotEmpty ||
          example.isNotEmpty) {
        bonusWordMeta[w] = WordMeta(
          word: w,
          meaning: meaning,
          synonyms: synonyms,
          antonyms: antonyms,
          example: example,
        );
      }
    }

    return GameContent(
      dailyTemplates: dailyTemplates,
      bucket1Words: bucket1Words,
      validBonusWords: validBonusWords,
      bonusWordMeta: bonusWordMeta,
    );
  }
}
