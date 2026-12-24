import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/brand_mark.dart';
import '../shared/policy_content.dart';
import '../shared/policy_screens.dart';
import 'auth_tokens.dart';

/// The frame every authentication screen sits in.
///
/// Light ground, one column on a phone, a centred column on a tablet, and two
/// columns on a desktop - the form on the reading side, the brand on the other.
/// The entrance is a short fade and rise; with reduced motion it is instant.
class AuthScaffold extends StatefulWidget {
  const AuthScaffold({
    required this.child,
    required this.header,
    this.brandPanel,
    this.showFooter = true,
    super.key,
  });

  /// Logo and language switch. It sits above everything, in both layouts, so
  /// moving between the two steps never moves it.
  final Widget header;

  final Widget child;

  /// The illustration and one line about the service. Shown beside the form on a
  /// wide window and above it on a phone.
  final Widget? brandPanel;
  final bool showFooter;

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold> with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(vsync: this, duration: AuthMotion.enter);

  @override
  void initState() {
    super.initState();
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool twoColumn = width >= AppBreakpoints.medium;
    final bool keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;

    final Widget form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AuthSizes.formWidth),
      child: widget.child,
    );

    final Widget body = twoColumn
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              // The brand takes the wider half on a desktop: the form should not
              // grow with the window, and the space beside it is where the product
              // explains itself.
              // The form comes first so it lands on the reading side - the right in
              // Arabic, the left in English - and the brand takes the other half.
              Expanded(child: Center(child: form)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.xl, start: AppSpacing.xxl),
                  child: Align(
                    alignment: AlignmentDirectional.center,
                    child: widget.brandPanel ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          )
        : form;

    return Scaffold(
      backgroundColor: AuthColors.background,
      // Dark icons on a light page, on both platforms.
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AuthColors.background,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: SafeArea(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => FocusScope.of(context).unfocus(),
            child: FadeTransition(
              opacity: CurvedAnimation(parent: _enter, curve: AuthMotion.curve),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(0, reduce ? 0 : 0.02),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: _enter, curve: AuthMotion.curve)),
                child: LayoutBuilder(builder: (BuildContext context, BoxConstraints c) {
                  final EdgeInsetsGeometry pad = EdgeInsetsDirectional.fromSTEB(
                    AuthSizes.pagePadding,
                    AppSpacing.lg,
                    AuthSizes.pagePadding,
                    keyboard ? AppSpacing.md : AppSpacing.lg,
                  );
                  if (twoColumn) {
                    // A desktop window is bounded, so the header and the two columns
                    // share its height directly. Scrolling here would leave an
                    // Expanded with nothing to expand into.
                    return Padding(
                      padding: pad,
                      child: Column(
                        children: <Widget>[
                          widget.header,
                          const SizedBox(height: AppSpacing.lg),
                          Expanded(child: Center(child: body)),
                          if (widget.showFooter) const AuthFooter(),
                        ],
                      ),
                    );
                  }
                  // The illustration is the first thing to go when the
                  // keyboard is up or the window is short: the form is the point
                  // of the screen. The consent line goes with it.
                  final bool showPanel = widget.brandPanel != null && !keyboard && c.maxHeight > 560;
                  final bool showFooter = widget.showFooter && !keyboard;
                  return SingleChildScrollView(
                    padding: pad,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        widget.header,
                        // Each part that comes and goes with the keyboard keeps
                        // its own slot, hidden rather than dropped. A shorter
                        // children list would move the form up the column, and
                        // moving it rebuilds the field: the keyboard the tap had
                        // just opened closes with the old field, and the new one
                        // is focused already, so it never asks for another.
                        Visibility(
                          visible: showPanel,
                          child: Column(
                            children: <Widget>[
                              const SizedBox(height: AppSpacing.lg),
                              Center(child: widget.brandPanel ?? const SizedBox.shrink()),
                              const SizedBox(height: AppSpacing.lg),
                            ],
                          ),
                        ),
                        Visibility(
                          visible: !showPanel,
                          child: const SizedBox(height: AppSpacing.xl),
                        ),
                        Center(child: body),
                        Visibility(
                          visible: showFooter,
                          child: const Column(
                            children: <Widget>[
                              SizedBox(height: AppSpacing.xl),
                              AuthFooter(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The MOVZI mark for a light ground: the brand's own artwork, never typed.
///
/// [MovziMark] picks the file by surface - the lime mark carries a white truck,
/// which vanishes on a light page, so the dark-ink variant is the one that
/// belongs here. The repository's only wordmark (assets/brand/wordmark_white.png)
/// is white and empty, so the horizontal lockup cannot be composed on a light
/// ground; the mark stands alone at header size, in the reading position.
class AuthLogo extends StatelessWidget {
  const AuthLogo({this.height = 40, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MOVZI',
      excludeSemantics: true,
      child: MovziMark(size: height, color: AppColors.ink),
    );
  }
}

/// The language switch: a small globe and the other language's own name, on a
/// neutral surface. The target is 48 even though the visual is 40.
class LanguageSwitcher extends ConsumerWidget {
  const LanguageSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool arabic = l10n.isArabic;
    return Semantics(
      button: true,
      label: l10n.languageSwitchLabel,
      child: SizedBox(
        height: 48,
        child: Center(
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AuthColors.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => ref.read(localeProvider.notifier).setLanguage(arabic ? 'en' : 'ar'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.language_rounded, size: AppSpacing.iconSm, color: AuthColors.textMuted),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      arabic ? 'EN' : 'عربي',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AuthColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo on the leading edge, language on the trailing one, in both directions.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: const <Widget>[AuthLogo(), LanguageSwitcher()],
    );
  }
}

/// One heading and one line of explanation. Nothing else: the brief's repeated
/// headings and marketing paragraphs are gone.
class AuthHeading extends StatelessWidget {
  const AuthHeading({required this.title, this.body, super.key});

  final String title;

  /// One short sentence when the screen has something to add. Nothing when the
  /// title and the control already say it: a heading followed by a sentence
  /// repeating it is the verbosity this pass removes.
  final String? body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: AuthColors.text,
          ),
        ),
        if (body != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            body!,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: AuthColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

/// The consent line under the button. Both halves open the policy they name, and
/// the wording matches what the app actually ships as its policy.
///
/// It is one paragraph, not a row of pieces. As separate widgets each link was
/// its own box, so a narrow phone broke the line between them: the conjunction
/// was left stranded at the end of the first line and the policy's name was
/// split across two, underline and all. One text span wraps the way a sentence
/// wraps, and the links keep their weight and underline inside it.
class AuthFooter extends StatefulWidget {
  const AuthFooter({super.key});

  @override
  State<AuthFooter> createState() => _AuthFooterState();
}

class _AuthFooterState extends State<AuthFooter> {
  late final TapGestureRecognizer _terms = TapGestureRecognizer()
    ..onTap = () => _open(termsDoc);
  late final TapGestureRecognizer _privacy = TapGestureRecognizer()
    ..onTap = () => _open(privacyPolicy);

  static String _held(String label) => label.replaceAll(' ', '\u00A0');

  /// Whether [text] fits on one line at the size it will actually be drawn.
  ///
  /// The two policy names are held together as one phrase, and a phrase wider
  /// than the page does not wrap - it clips. So the unit is only kept whole when
  /// it can be: on a phone with the text scaled right up, the line is allowed
  /// back in between the two names rather than cut off at the edge.
  static bool _fitsOnOneLine(
    String text,
    TextStyle style,
    TextScaler scaler,
    double width,
    TextDirection direction,
  ) {
    if (!width.isFinite) return true;
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final bool fits = painter.width <= width;
    painter.dispose();
    return fits;
  }

  void _open(PolicyDoc doc) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => PolicyScreen(doc: doc)),
    );
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    const TextStyle style = TextStyle(
      fontSize: 13,
      height: 1.5,
      color: AuthColors.textMuted,
    );
    final TextStyle link = style.copyWith(
      fontWeight: FontWeight.w600,
      color: AuthColors.primary,
      decoration: TextDecoration.underline,
      decorationColor: AuthColors.primary,
    );
    // The two policy names are one phrase, and the sentence breaks before it
    // rather than inside it: «بمتابعتك، إنت موافق على» on one line and
    // «شروط الاستخدام وسياسة الخصوصية» on the next. Held only at the spaces
    // inside each name, the line still broke between them, which read as two
    // separate clauses and left the second one alone on a line of its own.
    final String terms = _held(l10n.authTerms);
    final String join = _held(l10n.authAnd);
    final String privacy = _held(l10n.authPrivacy);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextDirection direction = Directionality.of(context);
    return LayoutBuilder(builder: (BuildContext context, BoxConstraints c) {
      // Bold, because the names are the bold half of the line: a measurement
      // that is a little too wide keeps the phrase whole only when it truly
      // fits, and the fallback below is the same sentence with one break in it.
      // Measured in the font the line is actually drawn in: the paragraph
      // inherits the family from the page, and a measurement in the wrong face
      // would decide the wrong thing.
      final TextStyle drawn = DefaultTextStyle.of(context).style.merge(link);
      final bool together =
          _fitsOnOneLine('$terms$join$privacy', drawn, scaler, c.maxWidth, direction);
      return Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: l10n.authTermsPrefix),
            TextSpan(text: terms, style: link, recognizer: _terms),
            TextSpan(text: together ? join : l10n.authAnd),
            TextSpan(text: privacy, style: link, recognizer: _privacy),
          ],
        ),
        style: style,
        textAlign: TextAlign.center,
      );
    });
  }
}

/// One scalable, decorative illustration for both sign-in flows.
class AuthIllustration extends StatelessWidget {
  const AuthIllustration({this.height = AuthSizes.illustrationHeight, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: height * 1.45,
        child: const FittedBox(
          fit: BoxFit.contain,
          child: CustomPaint(
            size: Size(300, 180),
            painter: _MovePainter(),
          ),
        ),
      ),
    );
  }
}

class _MovePainter extends CustomPainter {
  const _MovePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const green = AuthColors.primary;
    const lime = AuthColors.lime;
    const ink = AuthColors.text;
    const white = AuthColors.surface;
    const mint = Color(0xFFDDEEDD);
    final paint = Paint();

    void panel(double x, double y, double w, double h, double r, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        paint..color = color,
      );
    }

    void parcel(double x, double y, double w, double h, Color cardboard) {
      panel(x, y, w, h, 3, const Color(0xFFA26B39));
      panel(x + 1.5, y + 1.5, w - 3, h - 3, 2, cardboard);
      panel(x + w / 2 - 5, y + 1, 10, h * 0.38, 0.8, const Color(0xFFFFF0C8));
      panel(x + 6, y + h - 13, 14, 8, 1, white);
      panel(x + 8, y + h - 11, 9, 1.6, 0.5, green);
      panel(x + 8, y + h - 8, 6, 1.2, 0.5, green);
    }

    void wheel(double x) {
      final hub = Offset(x, 142);
      canvas.drawCircle(hub, 20, paint..color = ink);
      canvas.drawCircle(hub, 15, paint..color = const Color(0xFF285245));
      canvas.drawCircle(hub, 10, paint..color = white);
      canvas.drawCircle(hub, 5, paint..color = green);
    }

    // A low skyline and road keep the load silhouette legible at phone size.
    canvas.drawCircle(const Offset(153, 88), 80, paint..color = AuthColors.tint);
    panel(29, 79, 34, 60, 4, mint);
    panel(40, 70, 15, 12, 2, mint);
    panel(216, 44, 36, 95, 4, mint);
    panel(223, 37, 21, 11, 2, mint);
    panel(251, 74, 25, 65, 4, mint);
    for (final x in [223.0, 233.0, 243.0]) {
      for (final y in [52.0, 64.0]) {
        panel(x, y, 5, 7, 1, white);
      }
    }
    panel(12, 137, 276, 3, 1.5, mint);
    canvas.drawOval(const Rect.fromLTWH(27, 154, 247, 13), paint..color = mint);

    // Sealed cartons rest on the bed, with the top parcel spanning the seam.
    parcel(51, 65, 57, 44, const Color(0xFFFFCB82));
    parcel(109, 65, 61, 44, const Color(0xFFEDAA60));
    parcel(80, 23, 53, 42, const Color(0xFFFFD79B));

    // Chassis, dropside and cab.
    panel(40, 120, 220, 24, 5, ink);
    panel(36, 103, 140, 26, 4, green);
    panel(43, 110, 125, 4, 2, lime);
    panel(43, 119, 125, 3, 1.5, const Color(0xFF337058));
    final cab = Path()
      ..moveTo(180, 132)
      ..lineTo(180, 71)
      ..quadraticBezierTo(180, 63, 188, 63)
      ..lineTo(217, 63)
      ..quadraticBezierTo(224, 63, 229, 70)
      ..lineTo(247, 98)
      ..lineTo(258, 103)
      ..quadraticBezierTo(265, 106, 265, 114)
      ..lineTo(265, 132)
      ..close();
    canvas.drawPath(cab, paint..color = lime);
    final glass = Path()
      ..moveTo(189, 72)
      ..lineTo(218, 72)
      ..lineTo(235, 98)
      ..lineTo(189, 98)
      ..close();
    canvas.drawPath(glass, paint..color = green);
    panel(195, 77, 4, 16, 2, const Color(0xFF538373));
    panel(189, 105, 12, 4, 2, green);
    panel(253, 111, 12, 8, 2, white);
    panel(247, 129, 23, 10, 3, green);
    panel(36, 128, 9, 8, 2, const Color(0xFFFF9665));
    wheel(78);
    wheel(223);
  }

  @override
  bool shouldRepaint(covariant _MovePainter oldDelegate) => false;
}
