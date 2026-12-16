import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type scale. Two variants: the shipper reads at leisure, the driver reads
/// in sunlight at arm's length, so every driver size is one step larger and
/// heavier.
///
/// The family is Tajawal, the face the web app sets, bundled in assets/fonts
/// and declared in pubspec. Without it the phone falls back to the platform
/// font and the two surfaces stop looking like the same product.
abstract final class AppTypography {
  /// The bundled family name. Every style below is built on it.
  static const String family = 'Tajawal';

  static TextTheme shipper() => _base(scale: 1.0, weightBump: 0);
  static TextTheme driver() => _base(scale: 1.12, weightBump: 100);

  static TextTheme _base({required double scale, required int weightBump}) {
    FontWeight bump(FontWeight w) {
      final int index = FontWeight.values.indexOf(w);
      final int bumped = index + (weightBump >= 100 ? 1 : 0);
      final int target = bumped < 0
          ? 0
          : (bumped >= FontWeight.values.length ? FontWeight.values.length - 1 : bumped);
      return FontWeight.values[target];
    }

    /// Tajawal ships 400, 500, 700 and 800 only, so a 600 request resolves to
    /// the bold face here instead of to whatever each platform picks.
    FontWeight resolve(FontWeight w) => w == FontWeight.w600 ? FontWeight.w700 : w;

    TextStyle s(double size, FontWeight weight, {double height = 1.35, double? letterSpacing}) {
      return TextStyle(
        fontFamily: family,
        fontSize: size * scale,
        fontWeight: resolve(bump(weight)),
        height: height,
        letterSpacing: letterSpacing,
        color: AppColors.ink,
      );
    }

    return TextTheme(
      displaySmall: s(32, FontWeight.w700, height: 1.2),
      headlineMedium: s(26, FontWeight.w700, height: 1.2),
      headlineSmall: s(22, FontWeight.w700, height: 1.25),
      titleLarge: s(19, FontWeight.w600, height: 1.3),
      titleMedium: s(16, FontWeight.w600, height: 1.35),
      titleSmall: s(14, FontWeight.w600, height: 1.35),
      bodyLarge: s(16, FontWeight.w400, height: 1.5),
      bodyMedium: s(14, FontWeight.w400, height: 1.5),
      bodySmall: s(12.5, FontWeight.w400, height: 1.45),
      labelLarge: s(16, FontWeight.w600, height: 1.2),
      labelMedium: s(13.5, FontWeight.w600, height: 1.2),
      labelSmall: s(12, FontWeight.w600, height: 1.2, letterSpacing: 0.2),
    );
  }
}
