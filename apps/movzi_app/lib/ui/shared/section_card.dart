import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The card every block of content sits in: white on off-white, one radius,
/// one border. Nothing in this app draws its own container.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.onTap,
    this.highlighted = false,
    super.key,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(title!,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: AppColors.deepGreen)),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          child,
        ],
      ),
    );

    final radius = BorderRadius.circular(AppSpacing.radiusCard);
    return Material(
      color: AppColors.surface,
      elevation: onTap == null ? AppElevation.flat : 1,
      shadowColor: const Color(0x330B3D2E),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: highlighted
              ? AppColors.deepGreen
              : onTap == null
                  ? AppColors.divider
                  : Color.lerp(AppColors.divider, AppColors.outline, 0.45)!,
          width: highlighted ? 1.6 : 1,
        ),
      ),
      // A card that can be tapped is a control, so it is held at the 48 a thumb
      // needs: a dense history row measured 43 and read as a small target.
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48), child: content),
            ),
    );
  }
}

/// A label/value row used in summaries, receipts and the price breakdown.
class DetailRow extends StatelessWidget {
  const DetailRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.valueColor,
    super.key,
  });

  final String label;
  final String value;
  final bool emphasized;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle labelStyle =
        (emphasized ? text.titleMedium : text.bodyMedium) ?? const TextStyle();
    final TextStyle valueStyle = (emphasized ? text.titleMedium : text.bodyMedium)
            ?.copyWith(
              color: valueColor ?? (emphasized ? AppColors.deepGreen : null),
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
            ) ??
        const TextStyle();

    // One line when it fits: the label takes the room it needs, the amount keeps
    // its natural width. The old split gave the label a third of the row and the
    // amount two thirds, so «7 كم × 9.5 ج.م/كم» wrapped to three lines at 320
    // beside a two-character amount. When they cannot share a line, the label
    // takes the full width and the amount sits under it, right-aligned.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Measured in the direction the row is actually laid out in. Always
          // measuring right-to-left under-measured a mixed plate or amount on an
          // English screen, so the row chose one line and the value ran past the
          // card's edge.
          final TextDirection direction = Directionality.of(context);
          final scaler = MediaQuery.textScalerOf(context);
          final double labelWidth =
              _measure(label, labelStyle, constraints.maxWidth, direction, scaler);
          final double valueWidth =
              _measure(value, valueStyle, constraints.maxWidth, direction, scaler);
          if (labelWidth + valueWidth + AppSpacing.md <= constraints.maxWidth) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(child: Text(label, style: labelStyle)),
                const SizedBox(width: AppSpacing.sm),
                Text(value, style: valueStyle, textAlign: TextAlign.end),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(label, style: labelStyle),
              const SizedBox(height: AppSpacing.micro),
              Text(value, style: valueStyle, textAlign: TextAlign.end),
            ],
          );
        },
      ),
    );
  }

  static double _measure(
      String text, TextStyle style, double maxWidth, TextDirection direction, TextScaler scaler) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    final width = painter.didExceedMaxLines ? maxWidth : painter.width;
    painter.dispose();
    return width;
  }
}
