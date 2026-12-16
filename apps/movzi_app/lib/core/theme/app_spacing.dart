/// The 4-point spacing scale. Screens use these names, never raw numbers,
/// so vertical rhythm stays consistent between the two apps.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Screen padding. The driver app uses [driverScreen] because cheap phones
  /// in sunlight need the content pulled away from the bezel.
  static const double screen = 16;
  static const double driverScreen = 20;

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 20;

  /// Minimum touch targets. Material's floor is 48; the driver app uses 56
  /// and 64 for primary actions so a thumb hits it on a moving vehicle.
  /// The driver shell's bottom bar. Lists inside the shell keep this much room
  /// at the end so their last row is never under it.
  static const double navBarHeight = 76;

  static const double touchMin = 48;
  static const double driverTouch = 56;
  static const double driverPrimaryTouch = 64;
}
