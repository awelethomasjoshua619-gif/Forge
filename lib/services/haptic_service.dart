import 'package:flutter/services.dart';

/// Centralized tactile haptic feedback service for FORGE.
/// Delivers intentional physical sensations for key brotherhood milestones.
class HapticService {
  HapticService._();

  /// Crisp, light tick for card taps, reaction buttons, and toggles.
  static void light() => HapticFeedback.lightImpact();

  /// Medium pulse for sheet opens, sends, and navigation changes.
  static void medium() => HapticFeedback.mediumImpact();

  /// Heavy, satisfying impact for daily lock-ins, level ups, and challenge completions.
  static void heavy() => HapticFeedback.heavyImpact();

  /// Success vibration pattern for streak achievements and milestone unlocks.
  static void success() => HapticFeedback.vibrate();

  /// Wheel / selection tick for tab bar switches and picker changes.
  static void selection() => HapticFeedback.selectionClick();
}
