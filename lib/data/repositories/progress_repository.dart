import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:wow_clone/data/models/game_progress.dart';

class ProgressRepository {
  ProgressRepository(this._prefs);

  static const String _storageKey = 'wow_clone_progress_v1';
  final SharedPreferences _prefs;

  GameProgress load() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return GameProgress.initial();
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return GameProgress.fromJson(map);
    } catch (_) {
      return GameProgress.initial();
    }
  }

  Future<void> save(GameProgress progress) async {
    final encoded = jsonEncode(progress.toJson());
    await _prefs.setString(_storageKey, encoded);
  }

  Future<void> clear() async {
    await _prefs.remove(_storageKey);
  }
}
