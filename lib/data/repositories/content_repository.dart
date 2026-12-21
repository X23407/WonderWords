import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:wow_clone/data/models/level_model.dart';
import 'package:wow_clone/data/models/word_entry.dart';

class ContentRepository {
  const ContentRepository();

  Future<GameContent> loadAll() async {
    final wondersRaw = await rootBundle.loadString('assets/data/wonders.json');
    final dailyRaw = await rootBundle.loadString('assets/data/daily_puzzles.json');
    final bonusRaw = await rootBundle.loadString('assets/data/bonus_dictionary.json');

    final wondersJson = jsonDecode(wondersRaw) as Map<String, dynamic>;
    final dailyJson = jsonDecode(dailyRaw) as Map<String, dynamic>;
    final bonusJson = jsonDecode(bonusRaw) as Map<String, dynamic>;

    final wonders = (wondersJson['wonders'] as List<dynamic>)
        .map((e) => WonderModel.fromJson(e as Map<String, dynamic>))
        .toList();

    final dailyTemplates = (dailyJson['puzzles'] as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .toList();

    final bonusWordsRaw = bonusJson['words'] as Map<String, dynamic>? ?? {};
    final bonusDictionary = <String, WordMeta>{
      for (final entry in bonusWordsRaw.entries)
        entry.key.toUpperCase(): WordMeta.fromJson(
          entry.key,
          entry.value as Map<String, dynamic>,
        ),
    };

    return GameContent(
      wonders: wonders,
      dailyTemplates: dailyTemplates,
      bonusDictionary: bonusDictionary,
    );
  }
}
