import 'package:flutter/material.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import 'bidi.dart';
import 'zone_label.dart';
import 'job_status_labels.dart';
import 'money_text.dart';
import 'section_card.dart';

/// One job in a list: route, price, state. Used by the shipper's history, the
/// shipper's home and the driver's feed, so the same move reads the same way
/// on both sides of it.
class JobCard extends StatelessWidget {
  const JobCard({
    required this.job,
    required this.arabic,
    this.onTap,
    this.trailing,
    this.showPayout = false,
    this.dense = false,
    super.key,
  });

  final Job job;
  final bool arabic;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Drivers care about what they keep, not what the customer pays.
  final bool showPayout;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final VehicleClassInfo? vehicle = VehicleCatalog.byCode(job.vehicleCode);

    return SectionCard(
      onTap: onTap,
      padding: EdgeInsets.all(dense ? AppSpacing.sm : AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _StatusChip(status: job.status, label: jobStatusLabel(l10n, job.status)),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  // Isolated so the "#" stays in front in an Arabic paragraph.
                  l10n.jobNumber(isolateLtr(job.shortRef)),
                  style: text.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (vehicle != null)
                Text(
                  vehicle.name(arabic: arabic),
                  style: text.labelMedium?.copyWith(color: AppColors.inkMuted),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _RouteRow(
            icon: Icons.trip_origin_rounded,
            color: AppColors.deepGreen,
            text: job.pickupLabel(l10n.isArabic, l10n.pickupLabelShort),
          ),
          const SizedBox(height: AppSpacing.xxs),
          _RouteRow(
            icon: Icons.place_rounded,
            color: AppColors.danger,
            text: job.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  job.scheduledAt == null
                      ? CairoDate.relative(job.createdAt, arabic: arabic)
                      : CairoDate.dayOrDate(job.scheduledAt!, arabic: arabic),
                  style: text.bodySmall,
                ),
              ),
              if (job.distanceKm != null)
                Text(
                  '${job.distanceKm!.toStringAsFixed(job.distanceKm! % 1 == 0 ? 0 : 1)} '
                  '${arabic ? 'كم' : 'km'}',
                  style: text.bodySmall,
                ),
              const SizedBox(width: AppSpacing.sm),
              if (showPayout && job.driverPayout == null)
                Flexible(child: Text(l10n.payUnknown, style: text.labelMedium))
              else MoneyText(
                showPayout ? job.driverPayout! : job.total,
                arabic: arabic,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.label});

  final JobStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
      decoration: BoxDecoration(
        color: jobStatusFill(status),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: jobStatusColor(status),
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
