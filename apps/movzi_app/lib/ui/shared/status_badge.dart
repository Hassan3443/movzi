import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The five states a chip is allowed to mean, so two screens cannot pick two
/// different greens for the same fact. Each tone carries its own fill and its
/// own ink; the pair is the same one the palette defines for status text.
enum StatusTone { success, progress, pending, danger, neutral }

/// A small state chip: an icon and a word, never a colour on its own. The spec
/// asks for the label beside the colour everywhere, and an operations queue is
/// where that matters most: a wall of coloured dots is not a status.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
    this.dense = false,
    super.key,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool dense;

  static Color ink(StatusTone tone) => switch (tone) {
        StatusTone.success => AppColors.success,
        StatusTone.progress => AppColors.info,
        StatusTone.pending => AppColors.warning,
        StatusTone.danger => AppColors.danger,
        StatusTone.neutral => AppColors.inkMuted,
      };

  static Color fill(StatusTone tone) => switch (tone) {
        StatusTone.success => AppColors.successTint,
        StatusTone.progress => AppColors.infoTint,
        StatusTone.pending => AppColors.warningTint,
        StatusTone.danger => AppColors.dangerTint,
        StatusTone.neutral => AppColors.greenTint,
      };

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color color = ink(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? AppSpacing.xs : AppSpacing.sm,
        vertical: dense ? AppSpacing.micro : AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: fill(tone),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: dense ? 12 : 14, color: color),
            const SizedBox(width: AppSpacing.xxs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (dense ? text.labelSmall : text.labelMedium)
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// A number in a box: a count, a total, a duration. Used by the operations
/// summaries so three counters do not each invent their own size.
class CountPill extends StatelessWidget {
  const CountPill({required this.value, this.label, this.tone = StatusTone.neutral, super.key});

  final String value;
  final String? label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(value,
            style: text.titleMedium
                ?.copyWith(color: StatusBadge.ink(tone), fontWeight: FontWeight.w700)),
        if (label != null) ...<Widget>[
          const SizedBox(width: AppSpacing.xxs),
          Text(label!, style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
        ],
      ],
    );
  }
}
