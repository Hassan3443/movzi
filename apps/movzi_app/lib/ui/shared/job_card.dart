import 'package:movzi_app/core/material.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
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
          Wrap(
            // The state and the reference belong together at the reading edge; pushed
            // apart to both corners the reference floated on its own.
            alignment: WrapAlignment.start,
            spacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: AppSpacing.xxs,
            children: [
              // On the driver's side an unclaimed job is a new request, not a
              // search: «بندوّر على سواق قريب» describes the customer's wait, and a
              // driver reading it on their own card thought the app was telling
              // them the job already had someone looking.
              _StatusChip(
                status: job.status,
                label: showPayout && job.status == JobStatus.requested
                    ? l10n.newRequest
                    : jobStatusLabel(l10n, job.status),
              ),
              HeroMode(enabled: onTap != null, child: MoveRef(id: job.id)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          JobRoute(job: job),
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (vehicle != null) Text(vehicle.name(arabic: arabic), style: text.labelMedium),
                if (job.distanceKm != null)
                  Text(MoneyFormat.distanceKm(job.distanceKm!, arabic: arabic),
                      style: text.bodySmall),
                Text(
                    job.scheduledAt == null
                        ? CairoDate.relative(job.createdAt, arabic: arabic)
                        : CairoDate.dayOrDate(job.scheduledAt!, arabic: arabic),
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
                if (!showPayout) MoneyText(job.total, arabic: arabic),
              ]),
          // What the driver keeps closes the card: state, then where, then the money.
          if (showPayout) ...[
            const SizedBox(height: AppSpacing.xs),
            // The three facts a driver weighs before committing: what they are
            // paid, how they are paid, and how far they have to ride to reach the
            // load. The last one is not in the job payload yet, so the card says
            // so rather than leaving the driver to assume it is the trip distance.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _Fact(
                  icon: Icons.payments_outlined,
                  text: job.paymentMethod == 'cod' ? l10n.payCash : l10n.payOnline,
                  textTheme: text,
                ),
                if (job.commission != null)
                  _Fact(
                    icon: Icons.percent_rounded,
                    text:
                        '${l10n.commissionLabel} ${MoneyFormat.egp(job.commission!, arabic: arabic)}',
                    textTheme: text,
                  ),
                _Fact(
                  icon: Icons.route_rounded,
                  text: l10n.arrivalDistanceUnknown,
                  textTheme: text,
                  muted: true,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.driverPayoutLabel,
                style: text.labelMedium?.copyWith(color: AppColors.inkMuted)),
            if (job.driverPayout == null)
              Text(l10n.payUnknown, style: text.titleMedium)
            else
              MoneyText(job.driverPayout!,
                  arabic: arabic, style: text.headlineMedium, color: AppColors.deepGreen),
          ],
          if (trailing != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// One small fact with its icon, sized to sit three to a row on a phone.
class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.text,
    required this.textTheme,
    this.muted = false,
  });

  final IconData icon;
  final String text;
  final TextTheme textTheme;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final Color ink = muted ? AppColors.inkMuted : AppColors.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: AppSpacing.iconSm, color: ink),
        const SizedBox(width: AppSpacing.xxs),
        Text(text, style: textTheme.bodySmall?.copyWith(color: ink)),
      ],
    );
  }
}

class JobRoute extends StatelessWidget {
  const JobRoute({required this.job, super.key});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(children: [
      _RouteRow(
          icon: Icons.trip_origin_rounded,
          color: AppColors.greenMid,
          text: job.pickupLabel(l10n.isArabic, l10n.pickupLabelShort)),
      const SizedBox(height: AppSpacing.xs),
      _RouteRow(
          icon: Icons.place_rounded,
          color: AppColors.deepGreen,
          text: job.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort)),
    ]);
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
            style: Theme.of(context).textTheme.bodyLarge,
            maxLines: 2,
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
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

/// Available before the detail fetch completes, so the reference can fly
/// even when the destination is still loading.
class MoveRef extends StatelessWidget {
  const MoveRef({required this.id, super.key});
  final String id;

  /// The reference a person reads. Ids arrive as `job_<opaque>` or
  /// `job_seed_<n>`; slicing the last six characters of the raw id gave
  /// "#eed_13", a Latin fragment with a dangling underscore. Strip the
  /// namespace first, then keep the tail of what a person would call the move.
  static String shortRef(String id) {
    String rest = id;
    for (final String prefix in <String>['job_seed_', 'job_']) {
      if (rest.startsWith(prefix)) {
        rest = rest.substring(prefix.length);
        break;
      }
    }
    // Seeded ids carry a padded counter (`seed_01`, `seed_13`); the padding is
    // an artefact of the seed, not something a reader needs, so the reference
    // is one shape across the list: #1, #4, #13.
    if (RegExp(r'^[0-9]+$').hasMatch(rest)) {
      rest = rest.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
    }
    return rest.length <= 6 ? rest : rest.substring(rest.length - 6);
  }

  @override
  Widget build(BuildContext context) {
    final short = shortRef(id);
    return Hero(
        tag: 'move-$id',
        child: Material(
            color: AppColors.greenTint,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                child: Text(AppLocalizations.of(context).jobNumber(isolateLtr('#$short')),
                    style: Theme.of(context).textTheme.labelSmall))));
  }
}
