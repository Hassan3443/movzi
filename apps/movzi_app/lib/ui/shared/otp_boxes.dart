import 'package:flutter/services.dart';
import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// A code field drawn as separated digit boxes.
///
/// One real input sits behind the boxes, invisible and full width, so the OS
/// keyboard, paste, backspace, autofill and screen readers all behave normally;
/// the boxes are only what the driver sees. Tapping anywhere on the boxes puts
/// the caret in that field.
///
/// The number of boxes is the caller's, never guessed here: the delivery code
/// and the login code are different lengths and each has its own source of truth.
/// Digits are laid out left to right even inside an Arabic page - a code is not a
/// sentence, and «٤١٨٢» mirrored reads as a different number.
class OtpBoxes extends StatelessWidget {
  const OtpBoxes({
    required this.controller,
    required this.focusNode,
    required this.length,
    this.autofocus = false,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.hasError = false,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final bool autofocus;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    // The server issues four digits, so there are four boxes - but a pasted code
    // longer than that grows the row instead of losing its tail. A driver who
    // watches two digits vanish cannot tell whether he mistyped or the app ate
    // them.
    final int boxes = controller.text.length > length ? controller.text.length : length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => focusNode.requestFocus(),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // The input the keyboard and the accessibility tree talk to.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: inputFormatters,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                decoration: const InputDecoration(border: InputBorder.none),
                style: const TextStyle(height: 1),
              ),
            ),
          ),
          IgnorePointer(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < boxes; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: AppSpacing.xs),
                    _Box(
                      digit: i < controller.text.length ? controller.text[i] : '',
                      active: focusNode.hasFocus && i == controller.text.length,
                      filled: i < controller.text.length,
                      hasError: hasError,
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.digit,
    required this.active,
    required this.filled,
    required this.hasError,
    this.style,
  });

  final String digit;
  final bool active;
  final bool filled;
  final bool hasError;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final Color border = hasError
        ? AppColors.danger
        : active
            ? AppColors.deepGreen
            : filled
                ? AppColors.greenMid
                : AppColors.outline;
    return Container(
      width: 58,
      height: 68,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: border, width: active ? 2 : 1),
      ),
      child: Text(digit, style: style),
    );
  }
}
