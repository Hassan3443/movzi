import 'package:movzi_app/core/material.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import '../shared/job_status_labels.dart';
import '../shared/money_text.dart';
import '../shared/job_card.dart' show MoveRef;
import '../shared/zone_label.dart';

/// One move in the customer's list, built around the route.
///
/// The old card printed the words «التحميل» and «التسليم» where the two places
/// belong, because it read the label for a missing address instead of the
/// address. Here the route is the body of the card: where it started, where it
/// ended, and only then the state, the reference, the time and the price.
class MoveHistoryCard extends StatelessWidget {
  const MoveHistoryCard({
    required this.job,
    required this.arabic,
    this.onTap,
    this.action,
    this.highlighted = false,
    super.key,
  });

  final Job job;
  final bool arabic;
  final VoidCallback? onTap;

  /// The one action this move's state actually offers.
  final Widget? action;

  /// True for a running move: a tinted surface instead of a dark card.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final Color status = jobStatusColor(job.status);
    final DateTime? when = job.scheduledAt ?? job.lastActivityAt;
    final List<String> meta = <String>[
      if (when != null) CairoDate.relative(when, arabic: arabic),
      if (job.distanceKm != null && job.distanceKm! > 0)
        '${job.distanceKm!.toStringAsFixed(job.distanceKm! == job.distanceKm!.roundToDouble() ? 0 : 1)} ${arabic ? 'كم' : 'km'}',
    ];

    return Material(
      color: highlighted ? AppColors.greenTint : AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(
                color: highlighted ? AppColors.deepGreen.withValues(alpha: 0.18) : AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(children: <Widget>[
                Flexible(
                  child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  decoration: BoxDecoration(
                    color: status.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Text(
                    jobStatusLabel(l10n, job.status),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 12, fontWeight: FontWeight.w600, color: status),
                  ),
                ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '#${MoveRef.shortRef(job.id).toUpperCase()}',
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.labelSmall
                      ?.copyWith(fontSize: 12, color: AppColors.inkMuted),
                ),
              ]),
              const SizedBox(height: AppSpacing.sm),
              _Stop(
                icon: Icons.radio_button_unchecked_rounded,
                color: AppColors.deepGreen,
                title: _place(job, arabic, pickup: true, l10n: l10n),
                detail: _detail(job, arabic, pickup: true, l10n: l10n),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 9, top: 2, bottom: 2),
                child: Row(children: <Widget>[
                  Container(width: 1.5, height: 14, color: AppColors.divider),
                ]),
              ),
              _Stop(
                icon: Icons.location_on_rounded,
                color: AppColors.ink,
                title: _place(job, arabic, pickup: false, l10n: l10n),
                detail: _detail(job, arabic, pickup: false, l10n: l10n),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(children: <Widget>[
                Expanded(
                  child: Text(
                    meta.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: MoneyText(
                      job.total,
                      arabic: arabic,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ]),
              if (action != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Align(alignment: AlignmentDirectional.centerStart, child: action!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The zone name first, the street second, and a plain statement when there
  /// is neither - never the word "pickup" standing in for an address.
  String _place(Job job, bool arabic, {required bool pickup, required AppLocalizations l10n}) {
    final String zone = pickup
        ? job.pickupLabel(arabic, '')
        : job.dropoffLabel(arabic, '');
    if (zone.trim().isNotEmpty) return zone.trim();
    final String? address = pickup ? job.pickupAddress : job.dropoffAddress;
    if (address != null && address.trim().isNotEmpty) return address.trim();
    return pickup ? l10n.pickupUnavailable : l10n.dropoffUnavailable;
  }

  /// The street line, when it adds something the zone name did not already say.
  String? _detail(Job job, bool arabic, {required bool pickup, required AppLocalizations l10n}) {
    final String? address = (pickup ? job.pickupAddress : job.dropoffAddress)?.trim();
    if (address == null || address.isEmpty) return null;
    final String zone = _place(job, arabic, pickup: pickup, l10n: l10n);
    if (address == zone) return null;
    return address;
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.icon,
    required this.color,
    required this.title,
    this.detail,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                      fontSize: 15, fontWeight: FontWeight.w600, height: 1.35)),
              if (detail != null)
                Text(detail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
            ],
          ),
        ),
      ],
    );
  }
}
