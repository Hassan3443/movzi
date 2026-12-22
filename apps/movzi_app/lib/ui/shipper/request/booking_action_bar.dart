import 'package:movzi_app/core/material.dart';

import '../../../core/theme/tokens.dart';
import '../../shared/primary_action_button.dart';

/// The bar under every booking step: one action, full width, lime, and the
/// reason it is not available when it is not.
///
/// It sits outside the scrolling column, so the action is where the thumb
/// already is on every step, and it carries the safe-area inset itself rather
/// than leaving the last field to be covered by it.
class BookingActionBar extends StatelessWidget {
  const BookingActionBar({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.hint,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  /// Why the action is unavailable, said in the bar instead of in a toast after
  /// the customer has already pressed. Null when the action is available.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool enabled = onPressed != null && !busy;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider, width: AppSpacing.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (!enabled && hint != null && !busy)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      hint!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                ),
              PrimaryActionButton(
                label: label,
                icon: icon,
                busy: busy,
                tone: ActionTone.lime,
                height: 56,
                onPressed: onPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
