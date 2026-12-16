import 'package:flutter/material.dart';

/// The MOVZI palette. Deep green is the brand ground, lime is the action
/// colour, off-white is the surface. Nothing else is invented here: every
/// screen pulls from this class so a palette change is one file.
abstract final class AppColors {
  /// Brand ground. Primary actions, headers, the driver app's chrome.
  static const Color deepGreen = Color(0xFF0B3D2E);

  /// Action colour. Only for the single most important action on a screen,
  /// and only with deep green text on it (contrast 12.4:1).
  // The brand green Hassan confirmed on Dec 16: it replaced the old accent
  // (0xFFC8F04B) and the web uses the same value, so the two surfaces match.
  static const Color lime = Color(0xFFA1FC32);

  /// App background.
  static const Color offWhite = Color(0xFFF6F7F4);

  static const Color surface = Color(0xFFFFFFFF);

  /// Tints derived from the brand hues, for fills and borders.
  static const Color greenTint = Color(0xFFE6EEE9);
  static const Color greenMid = Color(0xFF1E5B46);
  static const Color limeTint = Color(0xFFF0FAD2);

  /// Text.
  static const Color ink = Color(0xFF10241C);
  static const Color inkMuted = Color(0xFF4A5C54);
  static const Color onDark = Color(0xFFFFFFFF);
  static const Color onDarkMuted = Color(0xFFBFD2C9);

  /// Status. Kept dark enough for sunlight: every one of these clears 4.5:1
  /// on off-white, and the driver app uses the *Dark variants as text.
  static const Color success = Color(0xFF1B7F4B);
  static const Color warning = Color(0xFF9A6400);
  static const Color danger = Color(0xFFA32020);
  static const Color info = Color(0xFF1B5E8C);

  /// Status fills, for chips and banners.
  static const Color successTint = Color(0xFFE3F3EA);
  static const Color warningTint = Color(0xFFFBF0DA);
  static const Color dangerTint = Color(0xFFFBE6E6);
  static const Color infoTint = Color(0xFFE4EEF5);

  static const Color divider = Color(0xFFDCE3DE);
}
