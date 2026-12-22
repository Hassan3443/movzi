import 'dart:ui' show PathMetric;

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

/// The brief's illustration: a small moving truck, a few boxes and a route,
/// drawn in the brand's two colours. Vector, no text, no external asset, and
/// excluded from the screen reader's walk because it says nothing the heading
/// does not.
class AuthIllustration extends StatelessWidget {
  const AuthIllustration({this.height = AuthSizes.illustrationHeight, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: height * 1.45,
        child: CustomPaint(painter: _MovePainter()),
      ),
    );
  }
}

class _MovePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint lime = Paint()..color = AuthColors.lime;
    final Paint green = Paint()..color = AuthColors.primary;
    final Paint tint = Paint()..color = AuthColors.tint;
    final Paint line = Paint()
      ..color = AuthColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    // A soft ground disc so the drawing sits on the page instead of floating.
    canvas.drawCircle(Offset(w * 0.5, h * 0.62), h * 0.34, tint);

    // Route: a dashed path from behind the truck to a pin on the right.
    final Path route = Path()
      ..moveTo(w * 0.12, h * 0.74)
      ..quadraticBezierTo(w * 0.34, h * 0.94, w * 0.62, h * 0.78);
    for (final PathMetric metric in route.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = distance + 8;
        canvas.drawPath(metric.extractPath(distance, next.clamp(0, metric.length)), line);
        distance = next + 6;
      }
    }

    // Two boxes, one behind the truck and one beside it.
    void box(double x, double y, double s) {
      final Rect rect = Rect.fromLTWH(x, y, s, s);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = AuthColors.surface);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..color = AuthColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.drawLine(Offset(x + s / 2, y), Offset(x + s / 2, y + s), line..strokeWidth = 1.5);
    }

    box(w * 0.30, h * 0.66, h * 0.16);
    box(w * 0.36, h * 0.70, h * 0.12);

    // The truck: a box body in deep green, a lime cab, two wheels.
    final double truckY = h * 0.44;
    final double truckH = h * 0.26;
    final double truckW = w * 0.42;
    final double x0 = w * 0.24;
    final RRect body = RRect.fromRectAndRadius(
      Rect.fromLTWH(x0, truckY, truckW * 0.66, truckH),
      const Radius.circular(6),
    );
    canvas.drawRRect(body, green);
    // The lime band along the body: the brand's one accent, not a gradient.
    canvas.drawRect(
      Rect.fromLTWH(x0 + 6, truckY + truckH * 0.55, truckW * 0.66 - 12, truckH * 0.16),
      lime,
    );
    final Path cab = Path()
      ..moveTo(x0 + truckW * 0.68, truckY + truckH * 0.30)
      ..lineTo(x0 + truckW * 0.90, truckY + truckH * 0.30)
      ..quadraticBezierTo(x0 + truckW, truckY + truckH * 0.36, x0 + truckW, truckY + truckH * 0.55)
      ..lineTo(x0 + truckW, truckY + truckH)
      ..lineTo(x0 + truckW * 0.68, truckY + truckH)
      ..close();
    canvas.drawPath(cab, lime);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x0 + truckW * 0.74, truckY + truckH * 0.36, truckW * 0.14, truckH * 0.22),
        const Radius.circular(3),
      ),
      Paint()..color = AuthColors.surface,
    );
    final Paint wheel = Paint()..color = AuthColors.text;
    canvas.drawCircle(Offset(x0 + truckW * 0.18, truckY + truckH + 4), h * 0.045, wheel);
    canvas.drawCircle(Offset(x0 + truckW * 0.84, truckY + truckH + 4), h * 0.045, wheel);
    canvas.drawCircle(Offset(x0 + truckW * 0.18, truckY + truckH + 4), h * 0.018, Paint()..color = AuthColors.surface);
    canvas.drawCircle(Offset(x0 + truckW * 0.84, truckY + truckH + 4), h * 0.018, Paint()..color = AuthColors.surface);

    // The destination pin.
    final double pinX = w * 0.80;
    final double pinY = h * 0.26;
    final Path pin = Path()
      ..addOval(Rect.fromCircle(center: Offset(pinX, pinY), radius: h * 0.055))
      ..addPath(
        Path()
          ..moveTo(pinX - h * 0.035, pinY + h * 0.03)
          ..lineTo(pinX, pinY + h * 0.115)
          ..lineTo(pinX + h * 0.035, pinY + h * 0.03)
          ..close(),
        Offset.zero,
      );
    canvas.drawPath(pin, green);
    canvas.drawCircle(Offset(pinX, pinY), h * 0.02, Paint()..color = AuthColors.surface);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
