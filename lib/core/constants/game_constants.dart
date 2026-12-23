/// Central tuning constants for the Words of Wonders blueprint.
/// Adjust costs, rewards, and thresholds here without touching UI code.
class GameConstants {
  const GameConstants._();

  static const String appName = 'WonderWords';
  static const String appSubtitle = 'Blueprint Edition • Ad-Free';

  // Economy (local only — no ads, no IAP, no tracking)
  static const int startingCoins = 120;
  static const int levelBaseReward = 20;
  static const int levelPerWordReward = 5;
  static const int dailyPuzzleReward = 60;
  static const int bonusJarThreshold = 5;
  static const int bonusJarReward = 25;
  static const int practiceReplayReward = 5;
  static const int replayNoRepeatWindow = 7;

  // Semantic hint costs
  static const int meaningHintCost = 10;
  static const int synonymHintCost = 15;
  static const int antonymHintCost = 15;
  static const int exampleHintCost = 10;

  // Progressive letter reveal costs (per word: 30, 35, 40, 45, ...)
  static const int letterRevealBaseCost = 30;
  static const int letterRevealStepCost = 5;

  static int letterRevealCost(int alreadyRevealedCount) =>
      letterRevealBaseCost + alreadyRevealedCount * letterRevealStepCost;

  // Wheel / gameplay rules
  static const int minWordLength = 3;

  // In-game feedback message duration (seconds, user-adjustable in Settings)
  static const int defaultToastSeconds = 4;
  static const int minToastSeconds = 2;
  static const int maxToastSeconds = 10;
}

enum ClueType {
  meaning,
  synonym,
  antonym,
  example;

  String get label {
    switch (this) {
      case ClueType.meaning:
        return 'Meaning';
      case ClueType.synonym:
        return 'Synonym';
      case ClueType.antonym:
        return 'Antonym';
      case ClueType.example:
        return 'Example';
    }
  }

  String get shortLabel {
    switch (this) {
      case ClueType.meaning:
        return 'DEF';
      case ClueType.synonym:
        return 'SYN';
      case ClueType.antonym:
        return 'ANT';
      case ClueType.example:
        return 'EX';
    }
  }

  int get cost {
    switch (this) {
      case ClueType.meaning:
        return GameConstants.meaningHintCost;
      case ClueType.synonym:
        return GameConstants.synonymHintCost;
      case ClueType.antonym:
        return GameConstants.antonymHintCost;
      case ClueType.example:
        return GameConstants.exampleHintCost;
    }
  }
}
