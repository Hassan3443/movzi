import 'package:movzi_app/core/material.dart';
import '../../core/theme/tokens.dart';

/// The one action a product exists for, drawn as the middle of its navigation.
///
/// Booking is the reason the customer app and the business app are open, so it
/// is not a tab among four: it is a brand-lime disc that sits above the bar, in
/// the middle, over a label that says what it does. Both shells draw it from
/// here, so the personal «حجز نقلة» and the business «طلب جديد» cannot drift
/// apart in size, colour, elevation or feedback.
///
/// It is an action, not a place: nothing stays selected after it is pressed, and
/// the shell keeps the destination the person was on.
class BrandAction extends StatelessWidget {
  const BrandAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.selected = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// True while the workflow this action opens is itself a destination (the
  /// business app's booking tab). The personal one is always false.
  final bool selected;

  /// The disc. Large enough to be the obvious target on a phone, small enough
  /// to leave room for the four destinations beside it.
  static const double diameter = 56;

  /// How far the disc rises above the bar's surface.
  static const double raise = 12;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool enabled = onPressed != null;
    final Duration change =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change;
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(diameter),
        // The label is part of the target: the disc alone is 56, and a thumb
        // aiming at the word under it should book too.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: change,
              curve: AppMotion.curve,
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                color: enabled ? AppColors.lime : AppColors.greenTint,
                shape: BoxShape.circle,
                // A hairline of dark green keeps the lime disc from melting
                // into the white bar on a bright screen; the selected state
                // thickens the same outline rather than adding a second one.
                border: Border.all(
                    color: AppColors.deepGreen,
                    width: selected ? AppSpacing.micro : 1),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.deepGreen.withValues(alpha: enabled ? 0.18 : 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon,
                  size: AppSpacing.iconLg,
                  color: enabled ? AppColors.deepGreen : AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.micro),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: text.labelSmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: enabled ? AppColors.deepGreen : AppColors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The same action where a bar does not exist: a filled branded button for a
/// wide window's rail or a page header. One look, two placements.
class BrandActionButton extends StatelessWidget {
  const BrandActionButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.add_rounded,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Widget child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(icon, size: AppSpacing.iconMd, color: AppColors.deepGreen),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelLarge?.copyWith(
                  color: AppColors.deepGreen, fontWeight: FontWeight.w700)),
        ),
      ],
    );
    return Material(
      color: onPressed == null ? AppColors.greenTint : AppColors.lime,
      elevation: onPressed == null ? AppElevation.flat : AppElevation.control,
      shadowColor: AppElevation.shadow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: onPressed == null ? BorderSide.none : const BorderSide(color: AppColors.deepGreen),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.touchMin),
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
          child: child,
        ),
      ),
    );
  }
}
