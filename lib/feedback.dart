import 'package:flutter/services.dart';

/// Centralized manager for device haptics, honoring player preferences in GameSettings.
class GameFeedback {
  GameFeedback._();

  /// Whether haptic vibration feedback is globally enabled by player settings.
  static bool hapticsEnabled = true;

  /// Trigger subtle light impact feedback.
  static void light() {
    if (hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  /// Trigger standard medium impact feedback.
  static void medium() {
    if (hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  /// Trigger pronounced heavy impact feedback.
  static void heavy() {
    if (hapticsEnabled) {
      HapticFeedback.heavyImpact();
    }
  }

  /// Trigger tactile selection click feedback.
  static void selection() {
    if (hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  /// Trigger standard alert vibration.
  static void vibrate() {
    if (hapticsEnabled) {
      HapticFeedback.vibrate();
    }
  }
}
