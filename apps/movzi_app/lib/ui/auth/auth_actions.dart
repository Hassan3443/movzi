import 'dart:async';

import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

import '../../l10n/app_localizations.dart';
import 'auth_tokens.dart';

/// The one action on the screen: lime, 56 high, dark green words, and an arrow
/// that points the way the language reads.
///
/// It keeps its size while it works - the spinner takes the icon's place rather
/// than the label's line - so the button never jumps under the thumb that just
/// pressed it.
class AuthPrimaryButton extends StatefulWidget {
  const AuthPrimaryButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.showArrow = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool showArrow;

  @override
  State<AuthPrimaryButton> createState() => _AuthPrimaryButtonState();
}

class _AuthPrimaryButtonState extends State<AuthPrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null && !widget.busy;
    final Color background = enabled ? AuthColors.lime : AuthColors.disabledBackground;
    final Color foreground = enabled ? AuthColors.primary : AuthColors.disabledText;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.98 : 1,
          duration: AuthMotion.press,
          curve: AuthMotion.curve,
          child: AnimatedContainer(
            duration: AuthMotion.focus,
            curve: AuthMotion.curve,
            height: AuthSizes.buttonHeight,
            decoration: BoxDecoration(
              color: background,
              boxShadow: enabled && !_down ? AppElevation.lift : null,
              border: enabled ? Border.all(color: AppColors.deepGreen) : null,
              borderRadius: BorderRadius.circular(AuthSizes.radiusField),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(AuthSizes.radiusField),
                onTap: enabled ? widget.onPressed : null,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: foreground,
                        ),
                      ),
                      if (widget.busy) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(foreground),
                          ),
                        ),
                      ] else if (widget.showArrow) ...<Widget>[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 21,
                          color: foreground,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short line under the control it is about. No banner, no icon-heavy alert:
/// the brief asks for compact, contextual errors, and a screen reader is told
/// about them as they appear.
class InlineAuthError extends StatelessWidget {
  const InlineAuthError({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.error_outline_rounded, size: 18, color: AuthColors.error),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: AuthColors.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The resend action, with the wait made visible.
///
/// The deadline is stored, not the remaining seconds, so a rebuild - or the app
/// coming back from the background - shows the true time left instead of
/// restarting the count.
class ResendCodeTimer extends StatefulWidget {
  const ResendCodeTimer({
    required this.seconds,
    required this.onResend,
    this.busy = false,
    this.clock,
    super.key,
  });

  /// Where the time comes from. The wall clock in the app, and a controllable one
  /// in a test: a countdown that reads DateTime.now() directly cannot be tested
  /// against fake time.
  final DateTime Function()? clock;

  /// The server's cooldown when it sends one, otherwise the UI default.
  final int seconds;
  final Future<void> Function() onResend;
  final bool busy;

  @override
  State<ResendCodeTimer> createState() => _ResendCodeTimerState();
}

class _ResendCodeTimerState extends State<ResendCodeTimer> with WidgetsBindingObserver {
  DateTime _deadline = DateTime.now();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _deadline = _now().add(Duration(seconds: widget.seconds));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        return;
      }
      setState(() {});
      if (remaining <= 0) {
        timer.cancel();
      }
    });
  }

  DateTime _now() => (widget.clock ?? DateTime.now)();

  int get remaining => _deadline.difference(_now()).inSeconds;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the background: the clock kept running even if the ticker did not.
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int left = remaining;
    if (left > 0) {
      final String clock =
          '${(left ~/ 60).toString().padLeft(2, '0')}:${(left % 60).toString().padLeft(2, '0')}';
      return Semantics(
        liveRegion: false,
        label: l10n.authResendIn(clock),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            l10n.authResendIn(clock),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: AuthColors.textMuted),
          ),
        ),
      );
    }
    return TextButton(
      onPressed: widget.busy ? null : () async {
        await widget.onResend();
        if (mounted) {
          _start();
        }
      },
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AuthColors.primary,
      ),
      child: Text(
        l10n.authResendNow,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}
