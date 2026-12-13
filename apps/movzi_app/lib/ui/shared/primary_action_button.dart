import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

enum ActionTone { primary, lime, danger, quiet }

/// The one button style both apps use. The driver variant is taller and its
/// label is heavier: it is pressed with a thumb, in sunlight, sometimes with
/// gloves. Size is not decoration here.
class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.tone = ActionTone.primary,
    this.height,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final ActionTone tone;
  final double? height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !busy;
    final double minHeight = height ?? AppSpacing.driverPrimaryTouch;

    Color background;
    Color foreground;
    switch (tone) {
      case ActionTone.primary:
        background = AppColors.deepGreen;
        foreground = AppColors.onDark;
      case ActionTone.lime:
        background = AppColors.lime;
        foreground = AppColors.deepGreen;
      case ActionTone.danger:
        background = AppColors.dangerTint;
        foreground = AppColors.danger;
      case ActionTone.quiet:
        background = AppColors.greenTint;
        foreground = AppColors.deepGreen;
    }
    if (!enabled) {
      background = AppColors.divider;
      foreground = AppColors.inkMuted;
    }

    final Widget content = busy
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              valueColor: AlwaysStoppedAnimation<Color>(foreground),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 22, color: foreground),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: minHeight,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Center(child: content),
        ),
      ),
    );
  }
}
