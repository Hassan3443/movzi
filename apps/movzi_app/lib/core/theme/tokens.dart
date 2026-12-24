import 'package:movzi_app/core/material.dart';

/// Where the layout stops being a phone screen. A wide window gets its own
/// arrangement (a side rail and composed columns), never a stretched phone.
abstract final class AppBreakpoints {
  /// The review's four ranges, as one place: a phone screen under [compact], a
  /// medium window up to [medium], the two-column layout from [medium], and a
  /// roomy window from [roomy] where a side rail can carry words as well as
  /// icons.
  static const double compact = 600;
  static const double medium = 840;
  static const double roomy = 1200;

  /// Below this the app is a phone screen with bottom tabs. Same threshold as
  /// [medium]: the review puts the step-and-summary layout at 840.
  static const double wide = medium;

  /// Narrower than any phone the app targets: the width the narrow check runs
  /// at, where a row has to give something up rather than ellipsise a fact.
  static const double narrow = 360;

  /// The widest a column of text and cards is allowed to get before it reads
  /// as a line that is too long to follow.
  static const double column = 720;
}

/// Fixed sizes a wide layout composes with.
class AppWide {
  /// The hero block never gets wider than this; past it the eye has to travel
  /// from the price on one edge to the status on the other. The review's widest
  /// content width, for the home screen and tracking.
  static const double shell = 1280;

  /// Account and payments: a list of rows reads badly past this.
  static const double accountPage = 1000;

  /// A form that is nothing but fields: login, verification, adding one item,
  /// a rating, proof of delivery.
  static const double form = 560;

  /// How tall the map is when it sits beside the move's card.
  static const double map = 360;

  /// Table columns: the amount and the move reference keep one width down the
  /// list so the numbers line up instead of drifting per row.
  static const double moneyColumn = 200;
  static const double refColumn = 24;

  /// The list pane of a two-pane screen: wide enough for a route and a price,
  /// narrow enough that the detail pane still has the window.
  static const double listPane = 420;

}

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
  /// on off-white *and on its own tint*, which is where a chip puts it. The
  /// first pair sat at 4.37:1 and 4.43:1 on their tints: just under the floor
  /// for body text, so both moved one step darker.
  static const Color success = Color(0xFF17753F);
  static const Color warning = Color(0xFF8F5C00);
  static const Color danger = Color(0xFFA32020);
  static const Color info = Color(0xFF1B5E8C);

  /// Status fills, for chips and banners.
  static const Color successTint = Color(0xFFE3F3EA);
  static const Color warningTint = Color(0xFFFBF0DA);
  static const Color dangerTint = Color(0xFFFCE8E6);
  static const Color infoTint = Color(0xFFE4EEF5);

  static const Color glass = Color(0x1FFFFFFF);

  /// A hairline between rows. Decorative: it never has to be seen to be
  /// understood, so it stays light.
  static const Color divider = Color(0xFFDCE3DE);

  /// The outline of a control that is meant to be recognised as one: an input,
  /// a switch, an unselected chip, a secondary button. Darker than a divider on
  /// purpose - a control has to clear 3:1 against its own surface to read as
  /// something you can press.
  static const Color outline = Color(0xFF788B82);

  /// The outline of a field that has the keyboard.
  static const Color focus = deepGreen;

  /// A selected option: a subtle green fill inside a dark-green outline. Used
  /// by the booking steps' choice cards and by filters.
  static const Color selectedFill = limeTint;
  static const Color selectedOutline = deepGreen;

  /// The stars on a rating. Gold, not lime: a rating is a judgement, and the
  /// brand action colour is for the thing the app wants you to do next.
  static const Color star = Color(0xFFB8860B);
  static const Color starFill = Color(0xFFF4C542);
}

/// The 4-point spacing scale. Screens use these names, never raw numbers,
/// so vertical rhythm stays consistent between the two apps.
abstract final class AppSpacing {
  static const double none = 0, visible = 1, disabled = .6;
  static const Size signature = Size(320, 180);

  /// The facts panel beside a case's documents on a wide screen.
  static const double opsPanel = 380;
  static const double hairline = 1, micro = 2, progress = 6, progressThin = 5;
  static const double iconTiny = 14,
      iconSm = 18,
      iconMd = 20,
      iconAction = 22,
      iconStep = 26,
      iconLg = 28,
      iconStatus = 30,
      mark = 40,
      star = 38,
      iconHero = 40,
      documentIcon = 42,
      avatar = 44,
      statusBadge = 52,
      touchLarge = 60,
      actionTall = 72,
      document = 84,
      photo = 96,
      mapPreview = 200,
      // The home hero's map: context for the trip, not the main event. Two thirds
      // of the preview height keeps the route legible and brings the trip card and
      // the action up the screen.
      mapHero = 132;
  static const double codeTracking = 10, sheetStart = .75, sheetMax = .92;
  // Layout rhythm: every spacing is a multiple of 8, except [xxs] (4), which
  // is the only value allowed inside a control (a chip's inner padding, a
  // badge). [sm] (12) is the half-step for text sitting directly above a
  // control; anything between two blocks of content is 8, 16, 24 or 32.
  // Icon and radius sizes are optical, not rhythm, and keep their own values.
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
  static const double driverScreen = 24;

  static const double radiusSm = 8;
  static const double radiusMd = 12;

  /// Content cards. The review asks for 16 to 20; a card and a bottom sheet
  /// used to share [radiusLg], so the card's corner was 24. The sheet keeps
  /// the larger corner it needs, the card gets its own.
  static const double radiusCard = 20;
  static const double radiusLg = 24;

  /// Minimum touch targets. Material's floor is 48; the driver app uses 56
  /// and 64 for primary actions so a thumb hits it on a moving vehicle.
  /// How much room a scrolling page keeps at its end when a sticky action bar
  /// sits over it: the driver's next-step bar (64) and the booking review's
  /// confirm bar, with their own padding and a gap. A page that reserved less
  /// put its last card - the money, usually - under the button.
  static const double stickyAction = 104;

  /// The tallest bottom bar a shell draws: the personal and business bars carry
  /// a 56 disc that rises 12 above the surface, over a label. Lists inside a
  /// shell keep this much room at the end so their last row is never under it,
  /// and a bar without the disc just leaves a little air under the content.
  static const double navBarHeight = 96;

  static const double touchMin = 48;
  static const double driverTouch = 56;
  static const double driverPrimaryTouch = 64;
}

/// Type scale. Two variants: the shipper reads at leisure, the driver reads
/// in sunlight at arm's length, so every driver size is one step larger and
/// heavier.
///
/// The family is Tajawal, the face the web app sets, bundled in assets/fonts
/// and declared in pubspec. Without it the phone falls back to the platform
/// font and the two surfaces stop looking like the same product.
abstract final class AppTypography {
  /// The bundled families. Both ship in the bundle so the swap can be looked at
  /// and undone without touching anything else: [family] is the one the app
  /// draws with, and every style below is built on it.
  static const String familyTajawal = 'Tajawal';
  static const String familyNoto = 'Noto Sans Arabic';
  static const String family = familyNoto;

  static TextTheme shipper({String? family}) =>
      _base(family: family ?? AppTypography.family, scale: 1.0, weightBump: 0);
  static TextTheme driver({String? family}) =>
      _base(family: family ?? AppTypography.family, scale: 1.12, weightBump: 100);

  static TextTheme _base({
    required String family,
    required double scale,
    required int weightBump,
  }) {
    FontWeight bump(FontWeight w) {
      final int index = FontWeight.values.indexOf(w);
      final int bumped = index + (weightBump >= 100 ? 1 : 0);
      final int target = bumped < 0
          ? 0
          : (bumped >= FontWeight.values.length ? FontWeight.values.length - 1 : bumped);
      return FontWeight.values[target];
    }

    /// Tajawal ships 400, 500, 700 and 800 only, so a 600 request resolves to
    /// the bold face here instead of to whatever each platform picks. Noto Sans
    /// Arabic has a real SemiBold, so there the 600 stands.
    FontWeight resolve(FontWeight w) =>
        w == FontWeight.w600 && family == familyTajawal ? FontWeight.w700 : w;

    /// Noto Sans Arabic sets a shade tighter than Tajawal in these line boxes, so
    /// every step gains one point and nothing reads smaller than it did. The gain is
    /// the same on each step, which leaves the gaps between steps exactly as they
    /// were (2, 2, 3, 5 and 8 points from caption to display) and keeps the ranking
    /// a ranking - at 12 points the point is worth 8% and at 32 it is worth 3%, so
    /// the bottom of the scale gains most, which is where small text is read.
    final double stepBump = family == familyNoto ? 1 : 0;

    TextStyle s(double size, FontWeight weight, {double height = 1.35, double? letterSpacing}) {
      return TextStyle(
        fontFamily: family,
        fontSize: (size + stepBump) * scale,
        fontWeight: resolve(bump(weight)),
        height: height,
        letterSpacing: letterSpacing,
        color: AppColors.ink,
      );
    }

    // Six steps, and nothing between them. The old scale ran 13 to 44 in
    // thirteen near-neighbours (16 and 16, 13 and 13.5), so nothing on a screen
    // outranked anything else. Arabic sits taller per line, so height is 1.6
    // everywhere and tracking is zero: Arabic joins its letters and spacing
    // them apart breaks the word.
    final TextStyle display = s(32, FontWeight.w700, height: 1.6);
    final TextStyle title = s(24, FontWeight.w700, height: 1.6);
    final TextStyle heading = s(19, FontWeight.w600, height: 1.6);
    // A row's own name is smaller than the section it sits in. Both used to be the same
    // 19 bold, so a list of rows read as a list of headings and nothing on the screen
    // outranked anything else (audit page 4).
    final TextStyle row = s(16, FontWeight.w500, height: 1.6);
    final TextStyle body = s(16, FontWeight.w400, height: 1.6);
    final TextStyle label = s(14, FontWeight.w500, height: 1.6);
    final TextStyle caption = s(12, FontWeight.w400, height: 1.6);

    return TextTheme(
      // Display: one per screen.
      displayLarge: display,
      displayMedium: display,
      displaySmall: display,
      headlineLarge: display,
      // Title: the screen's own name.
      headlineMedium: title,
      headlineSmall: title,
      // Heading: a section inside the screen; a row's name is one step below it.
      titleLarge: heading,
      titleMedium: row,
      titleSmall: row,
      // Body, label, caption.
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: caption,
      labelLarge: label,
      labelMedium: label,
      labelSmall: caption,
    );
  }
}

abstract final class AppElevation {
  static const double flat = 0, control = 2, overlay = 4;
  static const Color shadow = Color(0x550B3D2E);
  static const List<BoxShadow> lift = <BoxShadow>[
    BoxShadow(color: Color(0x240B3D2E), offset: Offset(0, 3), blurRadius: 7),
  ];
}

abstract final class AppMotion {
  static const change = Duration(milliseconds: 220), pulse = Duration(milliseconds: 1100);
  static const curve = Curves.easeOutCubic;
}

abstract final class AppContent {
  static const recentMoves = 3, pageSize = 20;
  static const addressLines = 3, notesLines = 4, notesMin = 2, reviewMin = 3, reviewLines = 5;
  static const clockTick = Duration(seconds: 1),
      ping = Duration(seconds: 30),
      tracking = Duration(seconds: 20),
      // The driver feed refreshes itself: a driver is not going to pull a list
      // down with a van key in their hand, and a feed that only moves when
      // touched reads as a dead app.
      feedPoll = Duration(seconds: 30),
      // A driver pings every 30 seconds. Three minutes without a point is not a
      // gap between pings, it is a position that has stopped being current, and
      // the tracker says so instead of showing it as where the van is.
      trackStaleAfter = Duration(minutes: 3),
      // How close a load may come to the vehicle's ceiling before the app asks
      // for a real measurement. One number, here, because it is a judgement and
      // not a law: 15% below the ceiling is close enough that a sofa described
      // from memory could be the piece that needs the next class up.
      classCeilingMargin = 0.15,
      expiryMargin = Duration(milliseconds: 10);
}

/// Shared product limits used by input controls, counters and progress labels.
abstract final class AppLimits {
  static const phoneLength = 14,
      minPhoneDigits = 10,
      loginDigits = 6,
      deliveryDigits = 4,
      photos = 4,
      // Hassan's answer on the condition photos: four is the ceiling, two are
      // enough to show what the load looked like.
      minConditionPhotos = 2;
  static const documents = 5, quantity = 99, floors = 30, dimensionDigits = 6;
  static const ratingMax = 5, reviewThreshold = 3, reviewLength = 300;
  static const schedulingWindow = Duration(days: 14);
  static const defaultHour = 10;
  static const double deliveryRadiusMeters = 500;
}
