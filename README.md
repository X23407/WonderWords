# WonderWords — Flutter Blueprint

An **ad-free, tracking-free, offline-first** Flutter clone of *Words of Wonders*, designed as a clean blueprint you can easily expand and restyle.

## Highlights

- **Zero ads, analytics, tracking, or IAP** — 100% local state via `shared_preferences`.
- **~100 curated campaign words** across **4 themed Wonders (18 levels)** + **7 rotating Daily Puzzles** + **116 bonus dictionary words**.
- **Semantic Clue Hint System + Progressive Letter Reveal** — spend local coins to unlock **Meaning**, **Synonym**, **Antonym**, or **Example** clues. If you are still stuck, reveal letters one by one on a word starting at **30 coins** (+5 coins for each next letter on that word: `30, 35, 40, ...`). Completing all letters auto-solves the word.
- **Circular Letter Wheel** — smooth drag-to-connect swipe trail with backtracking and animated **Shuffle**.
- **Bonus Words Jar** — extra valid words fill the jar and unlock bonus coin rewards.
- **Daily Puzzle** — date-based rotation with streak tracking and coin bonus.
- **Learned Dictionary** — searchable list of every word discovered with meanings, synonyms, antonyms, and examples.
- **Multi-platform** — Android (primary), Windows, and Web (centered portrait shell on wide screens).

## Architecture

```
lib/
  main.dart                 # Portrait lock, SharedPreferences bootstrap, ProviderScope
  app.dart                  # Material 3 theme + ResponsiveShell
  core/
    constants/              # GameConstants (all coin costs, rewards, jar threshold)
    services/               # AudioService placeholder hooks & HapticsService
    theme/                  # AppTheme & WonderPalette
    utils/                  # DateKey helper for daily rotation & streaks
    widgets/                # ResponsiveShell, WonderBackdrop, CoinPill
  data/
    models/                 # WordMeta, CrosswordWord, LevelModel, WonderModel, GameProgress
    repositories/           # ContentRepository (JSON assets) & ProgressRepository (prefs)
  state/
    providers.dart          # Riverpod 3 providers & ProgressNotifier
    game_controller.dart    # GameSessionController (shuffle, submit, clues, completion)
  features/
    splash/                 # Splash + first-launch 3-slide onboarding
    home/                   # Current wonder, Play CTA, Daily Puzzle card, quick links
    worlds/                 # Wonder chapters & level grid selector
    game/                   # CrosswordBoard, LetterWheel, ClueBubbleMenu, BonusJarSheet
    dictionary/             # Searchable learned words screen
    settings/               # Sound, haptics, replay onboarding, reset progress
assets/
  data/
    wonders.json            # Campaign chapters, levels, grid coordinates & word clues
    daily_puzzles.json      # Rotating daily puzzles
    bonus_dictionary.json   # Extra valid words metadata
```

## How to Customize

1. **Change coin costs or rewards**: Edit `lib/core/constants/game_constants.dart`.
2. **Add/edit words, meanings, synonyms, or antonyms**: Edit `assets/data/wonders.json` and `assets/data/daily_puzzles.json`.
   - Each crossword word uses `{ "word", "row", "col", "direction", "meaning", "synonyms", "antonyms", "example" }`.
   - Run `flutter test` after edits — the test suite validates that every word can be formed from the wheel letters, all grid crossings match, and every word has a meaning clue.
3. **Swap in real background images**: Replace the gradient/silhouette stack inside `lib/core/widgets/wonder_backdrop.dart` with `Image.asset(...)`.
4. **Add real sound effects**: Implement `AudioService` in `lib/core/services/audio_service.dart` using `audioplayers` or `just_audio` and drop SFX files into `assets/audio/`.

## Running

```bash
flutter run            # Android / connected device
flutter run -d windows # Windows desktop testing
flutter run -d chrome  # Web preview
flutter test           # Unit, dataset integrity, and widget tests
flutter analyze        # Static analysis
```
