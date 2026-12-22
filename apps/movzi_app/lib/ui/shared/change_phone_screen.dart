import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/phone_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_fields.dart';
import '../shared/async_state_view.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/wide_page.dart';

/// Changing the number that is the account.
///
/// This used to be an alert dialog with two bare text fields: no masked current
/// number, no country code, no format check, and no sign that the old number
/// stays live until the new one is confirmed. It is a screen now, because it is
/// the one setting that can hand the account to someone else if it is done
/// carelessly - and because the customer needs to read what it costs him before
/// he starts.
class ChangePhoneScreen extends ConsumerStatefulWidget {
  const ChangePhoneScreen({this.currentPhone, super.key});

  /// The number the account has now, for the masked line. Null before the
  /// profile has loaded, in which case the line is simply absent.
  final String? currentPhone;

  @override
  ConsumerState<ChangePhoneScreen> createState() => _ChangePhoneScreenState();
}

class _ChangePhoneScreenState extends ConsumerState<ChangePhoneScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();

  bool _busy = false;
  bool _codePhase = false;
  bool _done = false;
  bool _phoneTouched = false;
  bool _codeError = false;
  String? _error;
  String? _requestId;
  int _codeLength = 6;
  int _resendSeconds = 0;
  Timer? _resend;
  String _sentTo = '';

  @override
  void dispose() {
    _resend?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String? get _normalized => PhoneFormat.e164(_phone.text);

  /// The current number with its middle covered. The customer has to recognise
  /// his own number, not read it out for whoever is looking over his shoulder.
  String? get _maskedCurrent {
    final String? raw = widget.currentPhone;
    if (raw == null) {
      return null;
    }
    final String digits = raw.replaceAll(RegExp('[^0-9]'), '');
    // The national form keeps its leading zero, so the customer recognises the
    // number as the one in his hand and not as a string of digits.
    final String national = digits.startsWith('20') ? '0${digits.substring(2)}' : digits;
    if (national.length < 7) {
      return national;
    }
    return '${national.substring(0, 4)}•••••${national.substring(national.length - 2)}';
  }

  void _startCooldown() {
    _resend?.cancel();
    setState(() => _resendSeconds = 30);
    _resend = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _resendSeconds -= 1);
      if (_resendSeconds <= 0) {
        timer.cancel();
      }
    });
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? phone = _normalized;
    setState(() {
      _phoneTouched = true;
      _error = null;
      _codeError = false;
    });
    if (phone == null) {
      return;
    }
    if (widget.currentPhone != null && phone == PhoneFormat.e164(widget.currentPhone!)) {
      setState(() => _error = l10n.phoneChangeSame);
      return;
    }
    setState(() => _busy = true);
    try {
      final Map<String, Object?> result =
          await ref.read(sessionProvider.notifier).requestPhoneChange(phone);
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _codePhase = true;
        _requestId = result['requestId'] as String?;
        _sentTo = (result['phone'] as String?) ?? phone;
        final Object? length = result['codeLength'];
        if (length is int && length > 0) {
          _codeLength = length;
        }
        _code.clear();
      });
      _startCooldown();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = _phoneChangeError(context, error);
      });
    }
  }

  Future<void> _confirm() async {
    if (_requestId == null || _code.text.trim().length != _codeLength) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _codeError = false;
    });
    final Object? failure = await ref
        .read(sessionProvider.notifier)
        .verifyPhoneChange(_requestId!, _code.text.trim());
    if (!mounted) {
      return;
    }
    if (failure != null) {
      setState(() {
        _busy = false;
        _codeError = true;
        _error = _phoneChangeError(context, failure);
      });
      return;
    }
    setState(() {
      _busy = false;
      _done = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool phoneValid = _normalized != null;
    final bool showPhoneError = _phoneTouched && !phoneValid;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.phoneChangeTitle)),
      body: WidePage(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.md,
            AppSpacing.screen,
            AppSpacing.xl,
          ),
          children: <Widget>[
            if (_done)
              _SuccessState(onClose: () => Navigator.of(context).pop(true))
            else if (!_codePhase) ...<Widget>[
              if (_maskedCurrent != null) ...<Widget>[
                Text(
                  l10n.phoneChangeCurrent,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.inkMuted),
                ),
                const SizedBox(height: AppSpacing.xxs),
                // The number itself stays LTR: it is a number, not a sentence.
                // It sits at the reading start so it lines up under its label.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    _maskedCurrent!,
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(l10n.phoneChangeKeep, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.lg),
              EgyptPhoneInput(
                controller: _phone,
                label: l10n.phoneChangeNew,
                hint: l10n.phoneHint,
                error: showPhoneError ? l10n.invalidPhone : null,
                enabled: !_busy,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _send(),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryActionButton(
                label: l10n.phoneChangeSendCode,
                icon: Icons.sms_outlined,
                busy: _busy,
                height: AppSpacing.actionTall,
                onPressed: _busy || !phoneValid ? null : _send,
              ),
            ] else ...<Widget>[
              Text(
                l10n.phoneChangeVerifyTitle,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(l10n.phoneChangeSentTo, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xxs),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  _sentTo,
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              OtpInputField(
                controller: _code,
                length: _codeLength,
                error: _codeError,
                enabled: !_busy,
                onCompleted: _confirm,
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              PrimaryActionButton(
                label: l10n.phoneChangeConfirm,
                icon: Icons.check_rounded,
                busy: _busy,
                height: AppSpacing.actionTall,
                onPressed: _busy || _code.text.trim().length != _codeLength
                    ? null
                    : _confirm,
              ),
              const SizedBox(height: AppSpacing.sm),
              // Two ways back: ask for another code, or change the number that
              // the code is going to.
              Center(
                child: _resendSeconds > 0
                    ? Text(
                        // The same mm:ss the sign-in screen shows: "بعد 30"
                        // with no unit read as a count of something else.
                        l10n.authResendIn(
                          '${(_resendSeconds ~/ 60).toString().padLeft(2, '0')}:'
                          '${(_resendSeconds % 60).toString().padLeft(2, '0')}',
                        ),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      )
                    : TextButton(
                        onPressed: _busy ? null : _send,
                        child: Text(l10n.resendCode),
                      ),
              ),
              Center(
                child: TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _codePhase = false;
                            _code.clear();
                            _error = null;
                            _codeError = false;
                          }),
                  icon: const Icon(Icons.edit_outlined, size: AppSpacing.iconSm),
                  label: Text(l10n.phoneChangeChangeNumber),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SuccessState extends StatelessWidget {
  const _SuccessState({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      child: Column(
        children: <Widget>[
          const Icon(Icons.check_circle_rounded, size: 56, color: AppColors.success),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.phoneChangeSuccess,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.xxs),
          // What did not change, said out loud: the fear behind this flow is
          // losing the history along with the number.
          Text(
            l10n.phoneChangeKept,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryActionButton(
            label: l10n.done,
            height: AppSpacing.actionTall,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// The API's own reasons, in the customer's words. Anything else keeps the
/// message the API sent, which is written for a person already.
String _phoneChangeError(BuildContext context, Object error) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  if (error is ApiException) {
    final String message = error.message.toLowerCase();
    if (message.contains('already has an account')) {
      return l10n.phoneChangeTaken;
    }
    if (message.contains('already your number')) {
      return l10n.phoneChangeSame;
    }
    if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
      return l10n.errNetwork;
    }
  }
  return errorMessage(context, error);
}
