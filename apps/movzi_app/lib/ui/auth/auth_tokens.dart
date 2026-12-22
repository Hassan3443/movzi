import 'package:movzi_app/core/material.dart';

/// The authentication surface's palette and metrics.
///
/// The brief for the redesign (December 19) fixes these values, and they are
/// deliberately a hair lighter than the app's working screens: authentication is
/// the first thing a customer sees, and it should read as a page, not as a form
/// dropped on a coloured ground. Everything else in the app keeps pulling from
/// [AppColors]; this file is the one place the auth screens pull from, so the two
/// palettes cannot drift into each other by accident.
abstract final class AuthColors {
  /// Page ground: the app's own off-white. Authentication used to sit on a
  /// green-tinted white of its own, so the first screen and the app behind it
  /// were two slightly different products.
  static const Color background = Color(0xFFF6F7F4);
  static const Color surface = Color(0xFFFFFFFF);

  static const Color primary = Color(0xFF0B3D2E);
  static const Color lime = Color(0xFFA1FC32);

  static const Color text = Color(0xFF10241C);
  static const Color textMuted = Color(0xFF4A5C54);

  /// A field's own outline. It has to be visible enough to read as a control
  /// before anything is typed: the old one was a hairline tint at 1.2:1 against
  /// the white box, and the OTP boxes read as empty space (Hassan, section 11).
  static const Color border = Color(0xFF788B82);
  static const Color borderFocus = Color(0xFF0B3D2E);

  static const Color tint = Color(0xFFF0FAD2);

  static const Color error = Color(0xFFA32020);
  static const Color errorBackground = Color(0xFFFCE8E6);

  static const Color disabledBackground = Color(0xFFE5EAE7);
  static const Color disabledText = Color(0xFF68776F);
}

/// The auth screens' metrics, in one place.
abstract final class AuthSizes {
  /// The brief's page padding: 24 on a phone, wider windows keep the column.
  static const double pagePadding = 24;

  /// A form never gets wider than this on a tablet or a desktop.
  static const double formWidth = 440;

  static const double buttonHeight = 56;
  static const double fieldHeight = 58;
  static const double radiusField = 16;
  static const double radiusBox = 13;

  /// The OTP boxes: six of these fit a 320-wide phone with the page padding.
  static const double otpBoxWidth = 46;
  static const double otpBoxHeight = 58;
  static const double otpGap = 8;

  static const double illustrationHeight = 190;
  static const double illustrationMaxWidth = 280;
}

/// Motion for the auth screens, matching the brief's 250-300ms entrance and
/// 150-200ms focus transitions. [AppMotion] keeps the rest of the app's timings.
abstract final class AuthMotion {
  static const Duration enter = Duration(milliseconds: 280);
  static const Duration focus = Duration(milliseconds: 180);
  static const Duration press = Duration(milliseconds: 120);
  static const Duration shake = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOutCubic;
}
