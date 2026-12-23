# WonderWords

An **ad-free, tracking-free, offline-first** word-connect puzzle game built with Flutter, inspired by games like *Words of Wonders*.

## Highlights

- **Zero ads, analytics, tracking, or IAP** — 100% offline with local state stored via `shared_preferences`.
- **Two-bucket vocabulary (~23,910 words)**
  - **Bucket 1** (`bucket1_puzzle_words.json`): **1,800** curated general English words with meanings, synonyms, antonyms, and spoiler-free `____` examples used for puzzle generation and semantic clues.
  - **Bucket 2** (`bucket2_valid_words.txt`): **22,110** valid English words with offline definitions (plus synonyms, antonyms, and examples where available) accepted in the Bonus Words Jar and as safe board substitutions.
- **10 Chapters (Levels 1–100) + Endless Horizon (Level 101+)**
  - **10 distinct themed chapters** (10 levels each): *Sunlit Giza*, *Aegean Breeze*, *Kyoto Lantern*, *Alpine Crest*, *Emerald Canopy*, *Amber Canyon*, *Venice Twilight*, *Sahara Starlight*, *Nordic Aurora*, and *Ivory Citadel*.
  - Easy onboarding on **Levels 1–10**, followed by a repeating **5-level difficulty wave** with Peak bonus stars from **Level 11+**.
  - **Endless Horizon** unlocks after Level 100, tracking **Endless Levels Cleared**, **No-Hint Streak**, and **Best Streak**.
  - Deterministic sequential generator that avoids reusing words until fewer than 10 unused seeds remain in a tier, with a **7-level cooldown window**.
- **Smart Slot Substitution** — if you discover another valid word that fits an open crossword slot without conflicting with solved letters, revealed hints, bought clues, or crossing words, it is accepted right onto the board (standalone `-s` plurals/verbs discovered by the player are allowed, while generated puzzles never intentionally include them).
- **Floating Clue Bubble Menu + Progressive Letter Reveal**
  - Unlock **Meaning**, **Synonym**, **Antonym**, or **Example** clues with a compact floating menu and uniform tap-to-expand overlay pills.
  - Stuck on a word? Reveal letters one by one starting at **30 coins** (`30, 35, 40, ...` per word). Completing all letters auto-solves the word.
- **Bonus Words Jar, Daily Puzzle & Practice Replay**
  - Extra valid words fill the Bonus Words Jar for coin rewards; tap any word inside the jar to view its meaning, synonyms, antonyms, and example.
  - Date-based **Daily Puzzle** rotation with streak tracking.
  - **Replay Random** button on the Chapters screen to replay completed levels in isolated practice mode (`+5` coins, 7-game no-repeat window).
- **Themed Dictionary & Dictionary Practice**
  - Searchable learned-word dictionary supporting `*` and `?` wildcards, a hidden right-edge A–Z scrubber, and tap-to-expand color-coded cards.
  - Practice button generates fresh crosswords directly from your learned words.
- **Customizable inline feedback** — concise shrink-wrapped toast pills (no modal word pop-ups), tap to dismiss, adjustable `2s–10s` duration in Settings.
- **Multi-platform** — Android (primary), Windows, and Web (centered portrait shell on wide screens).

## Project Structure

```
lib/
  main.dart                 # Portrait lock, SharedPreferences bootstrap, ProviderScope
  app.dart                  # Material 3 theme + ResponsiveShell
  core/
    constants/              # GameConstants (coin costs, rewards, jar threshold, toast bounds)
    puzzle/
      word_rules.dart       # Bitmask filter, multiset check, -s plural check, crossing validator
      crossword_generator.dart  # Bounded pure-Dart crossword layout generator
      level_profile.dart    # LevelProfile (5-level wave) & LevelGenerator (L1..∞)
      substitution_resolver.dart # Safe slot substitution with full crossing integrity guards
    services/               # AudioService hooks & HapticsService
    theme/                  # AppTheme, WonderPalette (10 chapters + Endless Horizon)
    utils/                  # DateKey helper for daily rotation & streaks
    widgets/                # ResponsiveShell, WonderBackdrop, CoinPill
  data/
    models/                 # WordMeta, CrosswordWord, LevelModel, GameContent, GameProgress
    repositories/           # ContentRepository & ProgressRepository
  state/
    providers.dart          # Riverpod 3 providers, ProgressNotifier, saved substitution reload
    game_controller.dart    # GameSessionController (shuffle, submit, clues, hints, completion)
  features/
    splash/                 # Splash (with app icon) + first-launch onboarding
    home/                   # Current level CTA, Daily Puzzle card, quick links
    worlds/                 # 10-chapter roadmap, Endless Horizon card, Replay Random FAB
    game/                   # CrosswordBoard, LetterWheel, ClueBubbleMenu, BonusJarSheet, LevelCompleteDialog
    dictionary/             # Themed searchable dictionary + wildcard/scrubber + Practice FAB
    settings/               # Sound, haptics, toast duration, replay onboarding, reset progress
assets/
  icon/app_icon.png         # App logo & source icon
  data/
    bucket1_puzzle_words.json  # Curated 1,800-word puzzle & clue dictionary
    bucket2_valid_words.txt    # 22,110 valid English words (TSV: word, meaning, syn, ant, example)
    daily_puzzles.json         # Rotating daily puzzles
```

## Running & Building

```bash
flutter run                 # Run in debug mode on a connected device
flutter run --profile       # Profile mode (near-release scroll & animation speed)
flutter run -d windows      # Windows desktop testing
flutter run -d chrome       # Web preview

flutter analyze             # Static analysis
flutter test                # Unit, puzzle integrity, and widget tests

# Install a permanent release APK on a connected Android phone
flutter build apk --release
flutter install
```

## How to Customize

1. **Adjust economy & timings**: Edit `lib/core/constants/game_constants.dart`.
2. **Customize chapter themes or counts**: Edit `WonderPalette.chapters` and `WonderPalette.endlessTheme` in `lib/core/theme/wonder_palette.dart`.
3. **Tune difficulty wave**: Edit `LevelProfile.forLevel` in `lib/core/puzzle/level_profile.dart`.
4. **Update word lists**: Edit `assets/data/bucket1_puzzle_words.json`, `assets/data/bucket2_valid_words.txt`, or `assets/data/daily_puzzles.json`, then run `flutter test` to verify puzzle integrity, crossing consistency, and coverage.
5. **Add real sound effects**: Implement `AudioService` in `lib/core/services/audio_service.dart` (e.g. with `audioplayers` or `just_audio`) and bundle SFX under `assets/audio/`.

## Credits & Attribution

- **Word definitions, synonyms, antonyms & examples**: Derived from **WordNet 3.0** — Princeton University (https://wordnet.princeton.edu/).
- **Word frequency ranking** (used when selecting general English vocabulary for Buckets 1 & 2): Derived from **FrequencyWords** (`en_50k.txt`) by Hermit Dave (https://github.com/hermitdave/FrequencyWords).

## Disclaimer

*WonderWords is an independent project inspired by word-connect puzzle games such as Words of Wonders. It is not affiliated with, endorsed by, or associated with Fugo Games or Words of Wonders.*
