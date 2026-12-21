import 'package:flutter/services.dart';

/// Lightweight haptics wrapper respecting the user's Settings preference.
class HapticsService {
  const HapticsService();

  void letterTick({required bool enabled}) {
    if (!enabled) return;
    HapticFeedback.selectionClick();
  }

  void success({required bool enabled}) {
    if (!enabled) return;
    HapticFeedback.mediumImpact();
  }

  void error({required bool enabled}) {
    if (!enabled) return;
    HapticFeedback.lightImpact();
  }

  void tap({required bool enabled}) {
    if (!enabled) return;
    HapticFeedback.selectionClick();
  }

  void celebrate({required bool enabled}) {
    if (!enabled) return;
    HapticFeedback.heavyImpact();
  }
}
