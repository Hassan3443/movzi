import '../../data/api/api_exception.dart';
import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/requests.dart';
import '../../data/models/user.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'bidi.dart';
import 'brand_mark.dart';
import 'async_state_view.dart';
import 'primary_action_button.dart';

/// Phone plus a six-digit code. No password anywhere in MOVZI: the number is
/// the identity, and the code is issued by the API.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({required this.isDriver, super.key});

  final bool isDriver;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// The login card's fields: one filled surface, no outline until focus, so the
/// card reads as a form rather than a stack of boxes with four borders.
InputDecoration _loginField({
  required String? label,
  required String? hint,
  Widget? prefixIcon,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: prefixIcon,
    filled: true,
    fillColor: AppColors.offWhite,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      borderSide: const BorderSide(color: AppColors.deepGreen, width: 2),
    ),
  );
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final GlobalKey<FormState> _phoneForm = GlobalKey<FormState>();

  bool _codePhase = false;

  /// The digit count this server issued, taken from its own answer, or 0 when the
  /// server did not say (an older build). The field and the guard both follow it:
  /// a four-digit server is not refused by a client that expects six, and a server
  /// that says nothing is given the benefit of the doubt between four and eight.
  int _codeLength = 0;
  String? _requestId;
  String? _devCode;
  String? _localError;
  bool _demoBusy = false;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    // The name field sits outside the phone form, so it is checked here rather
    // than by a validator that would never run. An account created without it is
    // stored as «Driver», and that placeholder is what the customer reads.
    if (widget.isDriver && _name.text.trim().length < 2) {
      setState(() => _localError = l10n.nameRequired);
      return;
    }
    final FormState? form = _phoneForm.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
    });
    final OtpRequestResult? result =
        await ref.read(sessionProvider.notifier).requestOtp(_phone.text.trim());
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (result == null) {
        _localError = AppLocalizations.of(context).errNetwork;
        return;
      }
      _requestId = result.requestId;
      _devCode = result.devCode;
      _codeLength = result.codeLength;
      _codePhase = true;
      if (result.devCode != null && result.devCode!.isNotEmpty) {
        _code.text = result.devCode!;
      }
    });
  }

  /// The demo sign-in, for a hosted build that has no SMS and no OTP. It is
  /// never the main action and never silent about failing: when the server has
  /// the demo off it answers 404 and the screen says so in Arabic.
  Future<void> _demoSignIn() async {
    setState(() {
      _demoBusy = true;
      _localError = null;
    });
    final Object? error = await ref
        .read(sessionProvider.notifier)
        .demoSignIn(widget.isDriver ? '+201000000020' : '+201000000010');
    if (!mounted) {
      return;
    }
    setState(() {
      _demoBusy = false;
      if (error != null) {
        _localError = error is ApiException && error.failure == ApiFailure.notFound
            ? AppLocalizations.of(context).demoUnavailable
            : AppLocalizations.of(context).errNetwork;
      }
    });
  }

  Future<void> _verify() async {
    final String? requestId = _requestId;
    final int typed = _code.text.trim().length;
    final bool codeOk = _codeLength > 0
        ? typed == _codeLength
        : typed >= 4 && typed <= 8;
    if (requestId == null || !codeOk) {
      setState(() => _localError = AppLocalizations.of(context).loginCodeError);
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
    });
    final bool ok = await ref.read(sessionProvider.notifier).verifyOtp(
          requestId: requestId,
          code: _code.text.trim(),
          role: widget.isDriver ? UserRole.driver : UserRole.shipper,
          name: _name.text.trim().isEmpty ? null : _name.text.trim(),
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (!ok) {
        final error = ref.read(sessionProvider).error;
        _localError =
            error == null || error is ApiException && error.failure == ApiFailure.unauthorized
                ? AppLocalizations.of(context).loginCodeError
                : errorMessage(context, error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: widget.isDriver ? AppSpacing.driverScreen : AppSpacing.screen,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(children: [
                const MovziMark(size: AppSpacing.avatar, color: AppColors.lime),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                    child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text('MOVZI',
                            style:
                                theme.textTheme.displaySmall?.copyWith(color: AppColors.onDark)))),
                _LanguageChip(
                  label: l10n.isArabic ? 'EN' : 'ع',
                  onTap: () {
                    final LocaleController controller = ref.read(localeProvider.notifier);
                    controller.setLanguage(l10n.isArabic ? 'en' : 'ar');
                  },
                ),
              ]),
              const SizedBox(height: AppSpacing.xl),
              Row(children: <Widget>[
                Icon(
                  widget.isDriver ? Icons.local_shipping_rounded : Icons.inventory_2_outlined,
                  size: AppSpacing.iconSm,
                  color: AppColors.onDarkMuted,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    widget.isDriver ? l10n.signInAsDriver : l10n.signInAsShipper,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(color: AppColors.onDarkMuted),
                  ),
                ),
              ]),
              const SizedBox(height: AppSpacing.xs),
              Text(widget.isDriver ? l10n.navActive : l10n.moveNow,
                  style: theme.textTheme.headlineLarge?.copyWith(color: AppColors.onDark)),
              const SizedBox(height: AppSpacing.xs),
              Text(widget.isDriver ? l10n.driverSignInHint : l10n.startHint,
                  style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.onDark)),
              const SizedBox(height: AppSpacing.lg),
              // On a wide window the sign-in card keeps the form column's width on
              // the leading edge instead of stretching across the whole window.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppWide.form),
                  child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!_codePhase) ...<Widget>[
                      Text(l10n.signInTitle, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.signInSubtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Form(
                        key: _phoneForm,
                        child: TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.done,
                          autofillHints: const <String>[AutofillHints.telephoneNumber],
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                            LengthLimitingTextInputFormatter(AppLimits.phoneLength),
                          ],
                          decoration: _loginField(
                            label: l10n.phoneLabel,
                            hint: l10n.phoneHint,
                            prefixIcon: const Icon(Icons.phone_iphone_rounded),
                          ),
                          validator: (String? value) {
                            final String digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                            if (digits.length < AppLimits.minPhoneDigits) {
                              return l10n.invalidPhone;
                            }
                            return null;
                          },
                          onFieldSubmitted: (_) => _requestCode(),
                        ),
                      ),
                      if (widget.isDriver) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        TextFormField(
                          controller: _name,
                          textInputAction: TextInputAction.done,
                          decoration: _loginField(
                            label: l10n.nameLabel,
                            hint: l10n.nameHint,
                          ).copyWith(
                            // A hint has to read as an example, not as a name already
                            // typed in, so it is lighter than the theme's muted text.
                            hintStyle: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      PrimaryActionButton(
                        label: l10n.sendCode,
                        icon: Icons.arrow_forward_rounded,
                        busy: _busy,
                        onPressed: _busy ? null : _requestCode,
                      ),
                    ] else ...<Widget>[
                      Text(l10n.otpTitle, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        // The number is isolated so the leading + stays in front
                        // instead of being moved to the end by the Arabic paragraph.
                        l10n.otpSubtitle(isolateLtr(_phone.text.trim())),
                        style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: _codeLength > 0 ? _codeLength : 8,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.headlineMedium
                            ?.copyWith(letterSpacing: AppSpacing.codeTracking),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(_codeLength > 0 ? _codeLength : 8),
                        ],
                        decoration: _loginField(
                          label: l10n.otpLabel,
                          hint: '••••••',
                        ).copyWith(counterText: ''),
                        onSubmitted: (_) => _verify(),
                      ),
                      if (Env.isDev && _devCode != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.devCodeNotice(_devCode!),
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      PrimaryActionButton(
                        label: l10n.verifyCode,
                        busy: _busy,
                        onPressed: _busy ? null : _verify,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextButton(
                        onPressed: _busy ? null : _requestCode,
                        child: Text(l10n.resendCode),
                      ),
                    ],
                    if (_localError != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.dangerTint,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Text(
                          _localError!,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

                ),
              ),              // The demo entry lives outside the card, below the primary action it
              // is not competing with, and it says what it does instead of
              // looking like the way in. It is the hosted demo's door, not a
              // second login path.
              // It stays visible on the code step too: on the hosted demo there is
              // no SMS gateway, so a code that never arrives must not strand the
              // visitor with the demo door gone.
              if (Env.isDev) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                TextButton(
                  onPressed: _demoBusy || _busy ? null : _demoSignIn,
                  style: TextButton.styleFrom(foregroundColor: AppColors.onDark),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(l10n.demoSignIn),
                      Text(
                        l10n.demoSignInHint,
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              if (!widget.isDriver) ...[
                Text(
                  l10n.howItWorksTitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: AppColors.onDarkMuted),
                ),
                const SizedBox(height: AppSpacing.sm),
                _Bullet(text: l10n.howItWorks1, index: 1),
                _Bullet(text: l10n.howItWorks2, index: 2),
                _Bullet(text: l10n.howItWorks3, index: 3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text, required this.index});

  final String text;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: AppSpacing.iconAction,
            height: AppSpacing.iconAction,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.greenTint,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.deepGreen,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.onDark)),
          ),
        ],
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.greenTint,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.deepGreen,
                ),
          ),
        ),
      ),
    );
  }
}
