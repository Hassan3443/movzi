import 'package:movzi_app/core/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../l10n/app_localizations.dart';

/// The header every step of the booking flow wears.
///
/// The old one stacked a title, a step counter, a full-width progress bar and a
/// paragraph of instructions, which took a third of a small phone before the
/// first input. This is the same information in one compact band: back, title,
/// "1 من 4", and four segments that say where in the four steps the customer
/// stands. The segment fills animate, and they run right to left in Arabic.
class BookingStepHeader extends StatelessWidget implements PreferredSizeWidget {
  const BookingStepHeader({
    required this.step,
    required this.title,
    required this.onBack,
    this.stepCount = 4,
    this.notice,
    super.key,
  });

  final int step;
  final int stepCount;
  final String title;
  final VoidCallback onBack;

  /// A line the flow needs above the steps: photos that failed to upload, or
  /// the move this one is rebooked from. Null on most screens.
  final Widget? notice;

  static const double _bandHeight = 46;

  @override
  Size get preferredSize => const Size.fromHeight(58 + _bandHeight);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool animate = !MediaQuery.disableAnimationsOf(context);

    return Material(
      color: AppColors.offWhite,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.xxs,
            AppSpacing.screen,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  BackButton(onPressed: onBack),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // The counter sits with the title, not under it: it is the
                  // same sentence as the segments below and does not need a
                  // line of its own.
                  Semantics(
                    liveRegion: true,
                    label: l10n.stepOf('${step + 1}', '$stepCount'),
                    child: ExcludeSemantics(
                      child: Text(
                        l10n.stepCounterCompact('${step + 1}', '$stepCount'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.inkMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (notice != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                  child: notice!,
                ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                child: BookingProgressIndicator(
                  step: step,
                  stepCount: stepCount,
                  animate: animate,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four segments, one per step. Completed and current are dark green; the
/// current one is also taller, so it reads at a glance without colour alone.
class BookingProgressIndicator extends StatelessWidget {
  const BookingProgressIndicator({
    required this.step,
    this.stepCount = 4,
    this.animate = true,
    super.key,
  });

  final int step;
  final int stepCount;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < stepCount; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: i == stepCount - 1 ? 0 : AppSpacing.xxs),
              child: AnimatedContainer(
                duration: animate ? AppMotion.change : Duration.zero,
                curve: AppMotion.curve,
                height: i == step ? 6 : 4,
                decoration: BoxDecoration(
                  color: i <= step ? AppColors.deepGreen : AppColors.divider,
                  borderRadius: BorderRadius.circular(AppSpacing.xxs),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
