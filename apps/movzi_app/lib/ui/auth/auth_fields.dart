import 'package:flutter/services.dart';
import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

import '../../core/formatting/phone_format.dart';
import '../../l10n/app_localizations.dart';
import 'auth_tokens.dart';

/// The phone field: the flag, the country code that is not typed, and the number
/// the customer actually types.
///
/// The number is LTR in both languages, the country code is not editable, and the
/// field accepts every way an Egyptian mobile is written - including the Arabic
/// digits an Arabic keyboard produces. The value the screen reads is the raw text;
/// [PhoneFormat.e164] is what decides whether it is a number at all.
class EgyptPhoneInput extends StatefulWidget {
  const EgyptPhoneInput({
    required this.controller,
    required this.label,
    required this.hint,
    this.error,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final String? error;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  @override
  State<EgyptPhoneInput> createState() => _EgyptPhoneInputState();
}

class _EgyptPhoneInputState extends State<EgyptPhoneInput> {
  late final FocusNode _node = widget.focusNode ?? FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) {
      setState(() => _focused = _node.hasFocus);
    }
  }

  @override
  void dispose() {
    _node.removeListener(_onFocus);
    if (widget.focusNode == null) {
      _node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool invalid = widget.error != null;
    final bool largeDigits = MediaQuery.textScalerOf(context).scale(18) > 24;
    final Color border = invalid
        ? AuthColors.error
        : _focused
            ? AuthColors.borderFocus
            : AuthColors.border;
    const country = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ExcludeSemantics(child: EgyptFlag()),
        SizedBox(width: AppSpacing.xs),
        Text(
          PhoneFormat.countryCode,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: AuthColors.text,
          ),
        ),
      ],
    );
    final field = Directionality(
      textDirection: TextDirection.ltr,
      child: TextField(
        controller: widget.controller,
        focusNode: _node,
        enabled: widget.enabled,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        textAlignVertical: TextAlignVertical.center,
        textInputAction: TextInputAction.done,
        autofillHints: const <String>[AutofillHints.telephoneNumber],
        inputFormatters: const <TextInputFormatter>[PhoneInputFormatter()],
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: AuthColors.text,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: widget.hint,
          hintStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w400,
            color: AuthColors.textMuted,
          ),
        ),
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          widget.label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AuthColors.text,
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          textField: true,
          label: widget.label,
          child: AnimatedContainer(
            duration: AuthMotion.focus,
            curve: AuthMotion.curve,
            constraints: const BoxConstraints(minHeight: AuthSizes.fieldHeight),
            decoration: BoxDecoration(
              color: widget.enabled ? AuthColors.surface : AuthColors.disabledBackground,
              borderRadius: BorderRadius.circular(AuthSizes.radiusField),
              border: Border.all(
                color: border,
                width: _focused || invalid ? 2 : 1,
              ),
            ),
            padding: largeDigits
                ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs)
                : const EdgeInsetsDirectional.only(start: 16, end: 12),
            child: largeDigits
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      country,
                      const Divider(height: AppSpacing.sm, color: AuthColors.border),
                      field,
                    ],
                  )
                : Row(
                    children: <Widget>[
                      country,
                      const SizedBox(width: AppSpacing.sm),
                      Container(width: 1, height: 24, color: AuthColors.border),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: field),
                    ],
                  ),
          ),
        ),
        if (invalid) ...<Widget>[
          const SizedBox(height: 6),
          // Inline, under the field it belongs to, and announced: not a banner at
          // the bottom of the screen.
          Semantics(
            liveRegion: true,
            child: Text(
              widget.error!,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AuthColors.error,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The verification code: one editable field behind a row of boxes.
///
/// The boxes are the visual; the field underneath is what the keyboard, the
/// paste, the SMS autofill and the screen reader actually talk to. That is the
/// only way pasting a six-digit code and TalkBack both behave.
class OtpInputField extends StatefulWidget {
  const OtpInputField({
    required this.controller,
    required this.length,
    required this.onCompleted,
    this.error = false,
    this.enabled = true,
    this.focusNode,
    super.key,
  });

  final TextEditingController controller;
  final int length;
  final VoidCallback onCompleted;
  final bool error;
  final bool enabled;
  final FocusNode? focusNode;

  @override
  State<OtpInputField> createState() => _OtpInputFieldState();
}

class _OtpInputFieldState extends State<OtpInputField> with SingleTickerProviderStateMixin {
  late final FocusNode _node = widget.focusNode ?? FocusNode();
  late final AnimationController _shake =
      AnimationController(vsync: this, duration: AuthMotion.shake);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
    // The field takes the keyboard on arrival: the customer is here to type a code.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) {
        _node.requestFocus();
      }
    });
  }

  void _onText() {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (widget.controller.text.length >= widget.length) {
      widget.onCompleted();
    }
  }

  @override
  void didUpdateWidget(covariant OtpInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.error && !oldWidget.error) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _shake.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _shake.dispose();
    if (widget.focusNode == null) {
      _node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
      final int count = widget.length <= 0 ? 6 : widget.length;
      final double gap = AuthSizes.otpGap;
      // Six boxes have to fit a 320-wide phone with the page padding, so the box
      // width follows the room rather than the other way round.
      final double available = constraints.maxWidth - gap * (count - 1);
      final double boxWidth =
          (available / count).clamp(28.0, AuthSizes.otpBoxWidth).toDouble();
      final String text = widget.controller.text;
      return Semantics(
        label: l10n.authOtpBoxesLabel('$count'),
        textField: true,
        child: AnimatedBuilder(
          animation: _shake,
          builder: (BuildContext context, Widget? child) {
            final double dx = _shake.isAnimating
                ? 6 * (1 - _shake.value) * (0.5 - (0.5 - (_shake.value * 2 - 1).abs())) * 2
                : 0;
            return Transform.translate(offset: Offset(dx, 0), child: child);
          },
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Row(
                textDirection: TextDirection.ltr,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < count; i++) ...<Widget>[
                    if (i > 0) SizedBox(width: gap),
                    _Box(
                      width: boxWidth,
                      char: i < text.length ? text[i] : '',
                      focused: _node.hasFocus && i == text.length.clamp(0, count - 1),
                      filled: i < text.length,
                      error: widget.error,
                    ),
                  ],
                ],
              ),
              // The real field: invisible, but it owns the caret, the keyboard and
              // the paste. Sized over the boxes so a tap lands on it.
              Positioned.fill(
                child: Opacity(
                  opacity: 0.01,
                  child: TextField(
                    controller: widget.controller,
                    focusNode: _node,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    autofillHints: const <String>[AutofillHints.oneTimeCode],
                    maxLength: count,
                    style: const TextStyle(fontSize: 1, color: Colors.transparent),
                    inputFormatters: <TextInputFormatter>[
                      const _ArabicDigitsFormatter(),
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(count),
                    ],
                    decoration: const InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.width,
    required this.char,
    required this.focused,
    required this.filled,
    required this.error,
  });

  final double width;
  final String char;
  final bool focused;
  final bool filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final Color border = error
        ? AuthColors.error
        : focused
            ? AuthColors.borderFocus
            : filled
                ? AuthColors.border
                : AuthColors.border;
    return AnimatedContainer(
      duration: AuthMotion.focus,
      curve: AuthMotion.curve,
      width: width,
      height: AuthSizes.otpBoxHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AuthColors.tint : AuthColors.surface,
        borderRadius: BorderRadius.circular(AuthSizes.radiusBox),
        border: Border.all(color: border, width: focused || error ? 2 : 1),
      ),
      child: AnimatedSwitcher(
        duration: AuthMotion.focus,
        child: Text(
          char,
          key: ValueKey<String>(char),
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: AuthColors.text,
          ),
        ),
      ),
    );
  }
}

/// Arabic-Indic digits typed on an Arabic keyboard become the Latin digits the
/// API expects, as they are typed.
class _ArabicDigitsFormatter extends TextInputFormatter {
  const _ArabicDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String latin = PhoneFormat.toLatinDigits(newValue.text);
    if (latin == newValue.text) {
      return newValue;
    }
    return TextEditingValue(
      text: latin,
      selection: TextSelection.collapsed(offset: latin.length),
    );
  }
}

/// The Egyptian flag, drawn rather than typed: an emoji flag needs a font the
/// device may not ship, and a missing one leaves two boxes where the country
/// should be.
class EgyptFlag extends StatelessWidget {
  const EgyptFlag({this.width = 26, super.key});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * 0.66,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: CustomPaint(painter: _FlagPainter()),
      ),
    );
  }
}

class _FlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double h = size.height / 3;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, h), Paint()..color = const Color(0xFFCE1126));
    canvas.drawRect(Rect.fromLTWH(0, h, size.width, h), Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawRect(Rect.fromLTWH(0, h * 2, size.width, h), Paint()..color = const Color(0xFF000000));
    final Paint gold = Paint()..color = const Color(0xFFC09300);
    final Path eagle = Path()
      ..moveTo(size.width * 0.5, h * 1.25)
      ..lineTo(size.width * 0.56, h * 1.6)
      ..lineTo(size.width * 0.5, h * 1.85)
      ..lineTo(size.width * 0.44, h * 1.6)
      ..close();
    canvas.drawPath(eagle, gold);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.30, h * 1.45, size.width * 0.4, h * 0.10),
      gold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
