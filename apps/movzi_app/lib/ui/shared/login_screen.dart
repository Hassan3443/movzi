import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/formatting/phone_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/models/requests.dart';
import '../../data/models/user.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_actions.dart';
import '../auth/auth_fields.dart';
import '../auth/auth_scaffold.dart';
import '../auth/auth_tokens.dart';
import '../shared/async_state_view.dart';

/// Phone, then a six-digit code. No password anywhere in MOVZI: the number is
/// the identity and the API issues the code.
///
/// The layout follows the December 19 brief: a light page, the brand at the top,
/// one illustration, one heading, one field, one lime action. The two steps are
/// the same page with the middle replaced, so moving between them does not move
/// the header, the logo or the language switch.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({this.isDriver = false, this.showDemoDoor = Env.isDev, super.key});

  /// The driver app says what a driver is here for; everything else is shared.
  final bool isDriver;

  /// The hosted demo's door. It is compiled in only for a build made with
  /// MOVZI_DEV=true; the parameter exists so a test can exercise the door without
  /// building the whole app with the flag.
  final bool showDemoDoor;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final FocusNode _phoneNode = FocusNode();
  final FocusNode _codeNode = FocusNode();

  bool _codePhase = false;
  bool _busy = false;
  bool _demoBusy = false;

  /// True once the demo call has been waiting long enough that the screen should
  /// say why: the demo instance sleeps when idle, and a silent button for thirty
  /// seconds reads as a dead app.
  bool _demoSlow = false;
  bool _demoError = false;
  Timer? _demoSlowTimer;
  bool _sent = false;
  bool _phoneTouched = false;
  int _codeLength = 0;
  int _resendSeconds = 30;
  String? _requestId;
  String? _devCode;
  String? _error;
  bool _codeError = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(_refreshCodeButton);
  }

  void _refreshCodeButton() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _phoneNode.dispose();
    _codeNode.dispose();
    super.dispose();
  }

  String? get _normalizedPhone => PhoneFormat.e164(_phone.text);

  /// The inline phone error appears only after the customer has done something -
  /// typed and left the field, or pressed the button. An error under a field
  /// nobody has touched yet is an accusation, not help.
  String? _phoneError(AppLocalizations l10n) {
    if (!_phoneTouched) {
      return null;
    }
    final String digits = PhoneFormat.toLatinDigits(_phone.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return null;
    }
    if (digits.length < 10) {
      return l10n.authErrPhoneShort;
    }
    return _normalizedPhone == null ? l10n.authErrPhoneInvalid : null;
  }

  Future<void> _requestCode({bool resend = false}) async {
    if (_busy) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? phone = _normalizedPhone;
    setState(() {
      _phoneTouched = true;
      if (phone == null) {
        _error = l10n.authErrPhoneInvalid;
        return;
      }
      _busy = true;
      _error = null;
      _codeError = false;
    });
    if (phone == null) {
      return;
    }
    final OtpRequestResult? result = await ref.read(sessionProvider.notifier).requestOtp(phone);
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (result == null) {
        _error = l10n.authErrNetwork;
        return;
      }
      _requestId = result.requestId;
      _sent = result.sent;
      _devCode = result.devCode;
      _codeLength = result.codeLength > 0 ? result.codeLength : 6;
      _codePhase = true;
      _error = null;
      _codeError = false;
      _resendSeconds = 30;
      if (!resend) {
        _code.clear();
      } else {
        _code.clear();
        _error = null;
      }
      if (result.devCode != null && result.devCode!.isNotEmpty && Env.isDev) {
        // The hosted demo has no SMS gateway; the code is shown to the person
        // holding the phone rather than left to a message that will not come.
        _code.text = result.devCode!;
      }
    });
    if (mounted && _code.text.length < _codeLength) {
      _codeNode.requestFocus();
    }
    if (resend && mounted) {
      _showResent(l10n);
    }
  }

  void _showResent(AppLocalizations l10n) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.authResent),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _verify() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? requestId = _requestId;
    final String typed = _code.text.trim();
    if (_busy || requestId == null) {
      return;
    }
    if (typed.length != _codeLength) {
      setState(() {
        _codeError = true;
        _error = l10n.authErrCodeWrong;
      });
      _codeNode.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _codeError = false;
    });
    final bool ok = await ref.read(sessionProvider.notifier).verifyOtp(
          requestId: requestId,
          code: typed,
          role: widget.isDriver ? UserRole.driver : UserRole.shipper,
          name: null,
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (!ok) {
        _codeError = true;
        _error = _verifyMessage(l10n);
      }
    });
    if (!ok) {
      _codeNode.requestFocus();
    }
  }

  /// The server's answer, in the customer's words. The code the API returns says
  /// which failure this is; anything unrecognised is treated as a wrong code,
  /// which is the one that lets them try again immediately.
  String _verifyMessage(AppLocalizations l10n) {
    final Object? error = ref.read(sessionProvider).error;
    if (error is ApiException) {
      if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
        return l10n.authErrNetwork;
      }
      switch (error.code) {
        case 'otp_expired':
          return l10n.authErrCodeExpired;
        case 'rate_limited':
          return l10n.authErrTooMany;
        default:
          return l10n.authErrCodeWrong;
      }
    }
    return l10n.authErrCodeWrong;
  }

  /// The hosted demo's door. It is compiled in only for a build made with
  /// MOVZI_DEV=true, and it is the only way in when the server has no gateway.
  ///
  /// Every state of this call is visible: the tap acknowledges itself with a
  /// spinner, a wait longer than a few seconds says the server is waking up, and
  /// every failure ends in a sentence. Nothing about this path is silent.
  Future<void> _demoSignIn() async {
    if (_demoBusy) {
      return;
    }
    setState(() {
      _demoBusy = true;
      _demoSlow = false;
      _demoError = false;
      _error = null;
    });
    _demoSlowTimer?.cancel();
    _demoSlowTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _demoBusy) {
        setState(() => _demoSlow = true);
      }
    });
    final Object? error = await ref.read(sessionProvider.notifier).demoSignIn(widget.isDriver ? '+201000000020' : '+201000000010');
    _demoSlowTimer?.cancel();
    if (!mounted) {
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _demoBusy = false;
      _demoSlow = false;
      _demoError = error != null;
      if (error == null) {
        return;
      }
      if (error is TimeoutException) {
        _error = l10n.demoSlow;
      } else if (error is ApiException) {
        _error = switch (error.failure) {
          ApiFailure.notFound => l10n.demoUnavailable,
          ApiFailure.network || ApiFailure.timeout => l10n.authErrNetwork,
          _ => l10n.demoFailed,
        };
      } else {
        _error = l10n.demoFailed;
      }
    });
  }

  void _backToPhone() {
    setState(() {
      _codePhase = false;
      _code.clear();
      _error = null;
      _codeError = false;
    });
    _phoneNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? phoneError = _phoneError(l10n);
    final bool canContinue = _normalizedPhone != null;

    // On a phone the illustration is the whole panel: the heading under it already
    // says what the app is for, and saying it twice is what the brief calls a
    // redundant instruction. On a wide window it owns half the page, so it is
    // drawn larger there - at phone size it reads as a sticker beside the form.
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.medium;
    final Widget panel = AuthIllustration(
      height: wide ? 360 : AuthSizes.illustrationHeight,
    );

    return AuthScaffold(
      // The code step is the distraction-free one: the illustration belongs to the
      // welcome, not to a screen where the only job is six digits.
      brandPanel: _codePhase ? null : panel,
      header: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          if (_codePhase)
            IconButton(
              // Direction-aware: in Arabic the back arrow points right.
              // In Arabic the way back is to the right.
              icon: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.arrow_forward_rounded
                    : Icons.arrow_back_rounded,
                color: AuthColors.text,
                textDirection: TextDirection.ltr,
              ),
              tooltip: l10n.authEditNumber,
              onPressed: _busy ? null : _backToPhone,
            )
          else
            const AuthLogo(),
          const LanguageSwitcher(),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!_codePhase) ..._phoneStep(l10n, phoneError, canContinue) else ..._codeStep(l10n),
          if (_error != null && !_codePhase) InlineAuthError(message: _error!),
          // The demo door lives below the form, so its failures are reported below
          // it too - including on the code step, where the door also sits.
          if (_error != null && _codePhase && _demoError) InlineAuthError(message: _error!),
          const SizedBox(height: AppSpacing.md),
          if (widget.showDemoDoor) ...<Widget>[
            OutlinedButton(
              onPressed: _demoBusy || _busy ? null : _demoSignIn,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                // The door carries two lines of text, so its height comes from
                // them rather than from the 52 a one-line button needs. With the
                // stock padding the hint sat on the button's bottom edge on a
                // phone whose text runs a little taller than this one.
                padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                side: const BorderSide(color: AuthColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AuthSizes.radiusField),
                ),
                foregroundColor: AuthColors.primary,
              ),
              child: _demoBusy
                  // The tap is acknowledged here, not thirty seconds later: the
                  // label says what is happening and the spinner shows it is moving.
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            _demoSlow ? l10n.demoWaking : l10n.demoSignIn,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          l10n.demoSignIn,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: AuthColors.primary,
                          ),
                        ),
                        Text(
                          l10n.demoSignInHint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: AuthColors.textMuted,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _phoneStep(AppLocalizations l10n, String? phoneError, bool canContinue) {
    return <Widget>[
      // The driver app is its own product, not the customer app with a different
      // sentence: a driver sees a driver badge, a driver title and a driver's
      // reason to be here before typing anything.
      if (widget.isDriver) ...<Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AuthColors.primary,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.local_shipping_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                l10n.authDriverBadge,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      // The heading and the field say everything the first screen needs: what
      // this is, and where the number goes. The line under the field that
      // promised a code the button already promises is gone (Hassan, section 7).
      AuthHeading(
        title: widget.isDriver ? l10n.onboardingTitle : l10n.authWelcomeTitle,
      ),
      const SizedBox(height: AppSpacing.xl),
      EgyptPhoneInput(
        controller: _phone,
        focusNode: _phoneNode,
        label: l10n.authMobileLabel,
        hint: l10n.authMobileHint,
        error: phoneError,
        enabled: !_busy,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => canContinue ? _requestCode() : setState(() => _phoneTouched = true),
      ),
      const SizedBox(height: AppSpacing.lg),
      AuthPrimaryButton(
        label: l10n.authContinue,
        busy: _busy,
        // Disabled until the number is a number: the strongest element on the
        // screen is also an honest one.
        onPressed: canContinue ? _requestCode : null,
      ),
    ];
  }

  List<Widget> _codeStep(AppLocalizations l10n) {
    return <Widget>[
      // The verification mark: a quiet green disc, gone when the keyboard is up on
      // a short screen so the code and the button stay visible. It keeps its slot
      // when it goes: dropping it would move the boxes up the column and rebuild
      // the field that owns the keyboard.
      Visibility(
        visible: MediaQuery.sizeOf(context).height > 640,
        child: Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(color: AuthColors.tint, shape: BoxShape.circle),
            child: const Icon(Icons.sms_outlined, size: 36, color: AuthColors.primary),
          ),
        ),
      ),
      Visibility(
        visible: MediaQuery.sizeOf(context).height > 640,
        child: const SizedBox(height: AppSpacing.lg),
      ),
      AuthHeading(
        title: l10n.authOtpTitle,
        // Where the code went is the one thing this screen has to add. When it
        // was not sent, the failure message says so: the old fallback line
        // explained the server's SMS gateway to a customer.
        body: _sent ? l10n.authOtpSentTo('$_codeLength') : null,
      ),
      const SizedBox(height: 4),
      Text(
        // The number on its own line, LTR, so the plus and the digits cannot be
        // reordered by the Arabic paragraph around them.
        PhoneFormat.pretty(_phone.text),
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500,
          color: AuthColors.text,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: _busy ? null : _backToPhone,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            foregroundColor: AuthColors.primary,
          ),
          child: Text(
            l10n.authEditNumber,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      OtpInputField(
        controller: _code,
        focusNode: _codeNode,
        length: _codeLength > 0 ? _codeLength : 6,
        error: _codeError,
        enabled: !_busy,
        onCompleted: _verify,
      ),
      if (_error != null) InlineAuthError(message: _error!),
      const SizedBox(height: AppSpacing.md),
      AuthPrimaryButton(
        label: l10n.verifyCode,
        busy: _busy,
        showArrow: false,
        onPressed: _code.text.length == _codeLength ? _verify : null,
      ),
      const SizedBox(height: AppSpacing.xs),
      Center(
        child: ResendCodeTimer(
          // A new code restarts the wait; the key is what tells the timer that a
          // new one was requested.
          key: ValueKey<String>('resend-$_requestId'),
          seconds: _resendSeconds,
          busy: _busy,
          onResend: () => _requestCode(resend: true),
        ),
      ),
      if (Env.isDev && _devCode != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            l10n.devCodeNotice(_devCode!),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AuthColors.textMuted),
          ),
        ),
    ];
  }
}
