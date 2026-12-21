import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Sound effect events supported by the game.
/// Replace [PlaceholderAudioService] with an `audioplayers`/`just_audio`
/// implementation once real SFX files are added under `assets/audio/`.
enum SfxEvent {
  letterSelect,
  letterReveal,
  wordFound,
  bonusWordFound,
  invalidWord,
  alreadyFound,
  shuffle,
  hintUnlocked,
  levelComplete,
  coinCollect,
  buttonTap,
}

abstract class AudioService {
  void play(SfxEvent event, {required bool enabled});
}

/// Clean placeholder audio service with a subtle system sound hook for letter
/// reveals. Keeps the blueprint dependency-light until real audio files (like
/// a custom chime `.wav`/`.mp3`) are added under `assets/audio/`.
class PlaceholderAudioService implements AudioService {
  const PlaceholderAudioService();

  @override
  void play(SfxEvent event, {required bool enabled}) {
    if (!enabled) return;
    if (event == SfxEvent.letterReveal) {
      // Audible stand-in until a custom dingle SFX asset is wired up.
      SystemSound.play(SystemSoundType.click);
    }
    if (kDebugMode) {
      // Hook point: trigger custom audio asset playback here later.
    }
  }
}
