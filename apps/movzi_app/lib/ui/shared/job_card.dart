import 'package:flutter/services.dart';
import 'package:movzi_app/core/material.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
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
    this.intakePaused = false,
    super.key,
  });

  final Job job;
  final bool arabic;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Drivers care about what they keep, not what the customer pays.
  final bool showPayout;
  final bool dense;

  /// True on the driver's feed while intake is paused. The offers loaded before
  /// the pause stay on screen, but they cannot keep calling themselves new.
  final bool intakePaused;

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
                    ? (intakePaused ? l10n.requestArrivedBeforePause : l10n.newRequest)
                    // On the driver's own card the driver is the reader, so the
                    // chip speaks in his voice too: «السواق وصل» told him about
                    // himself in the third person.
                    : jobStatusLabel(l10n, job.status, asDriver: showPayout),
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
          // What the driver keeps closes the card: state, then where, then the
          // money. The three amounts are the server's own fields and they add up
          // on screen, so a driver can check 250 - 38 = 212 without trusting a
          // total the app worked out for itself.
          if (showPayout) ...[
            const SizedBox(height: AppSpacing.xs),
            _Fact(
              // The label beside it already says «كاش عند التسليم» or «مدفوع
              // أونلاين», so the glyph is decoration: a screen reader that read
              // it too would say the payment twice.
              excludeIconFromSemantics: true,
              icon: job.paymentMethod == 'cod'
                  ? Icons.payments_outlined
                  : Icons.credit_card_rounded,
              text: job.paymentMethod == 'cod' ? l10n.payCash : l10n.payOnline,
              textTheme: text,
            ),
            const SizedBox(height: AppSpacing.xs),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            if (job.total > 0)
              _MoneyLine(
                label: l10n.totalLabel,
                value: MoneyFormat.egp(job.total, arabic: arabic),
                textTheme: text,
              ),
            if (job.commission != null)
              _MoneyLine(
                label: l10n.commissionLabel,
                // A deduction, so it carries its sign: two positive numbers that
                // happen to subtract is a sum the reader has to do in their head.
                // signedEgp isolates the figure, so the minus stays in front of
                // the number in an Arabic row instead of trailing it.
                value: MoneyFormat.signedEgp(-job.commission!, arabic: arabic),
                textTheme: text,
                muted: true,
              ),
            const SizedBox(height: AppSpacing.xxs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Text(l10n.driverPayoutLabel,
                      style: text.labelMedium?.copyWith(color: AppColors.inkMuted)),
                ),
                Flexible(
                  child: job.driverPayout == null
                      ? Text(l10n.payUnknown, style: text.titleMedium, textAlign: TextAlign.end)
                      : MoneyText(job.driverPayout!,
                          arabic: arabic,
                          style: text.headlineMedium,
                          color: AppColors.deepGreen),
                ),
              ],
            ),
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

/// One amount on its own line, label at the reading edge, figure at the other.
class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.label,
    required this.value,
    required this.textTheme,
    this.muted = false,
  });

  final String label;
  final String value;
  final TextTheme textTheme;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final Color ink = muted ? AppColors.inkMuted : AppColors.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(label, style: textTheme.bodyMedium?.copyWith(color: ink)),
          ),
          // Big system text on a 320 phone wraps the figure rather than pushing
          // it out of the card; a clipped amount is worse than a wrapped one.
          Flexible(
            flex: 2,
            child: Text(
              value,
              style: textTheme.titleSmall?.copyWith(color: ink),
              textAlign: TextAlign.end,
            ),
          ),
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
    this.excludeIconFromSemantics = false,
  });

  final IconData icon;
  final String text;
  final TextTheme textTheme;
  final bool excludeIconFromSemantics;

  @override
  Widget build(BuildContext context) {
    const Color ink = AppColors.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (excludeIconFromSemantics)
          ExcludeSemantics(child: Icon(icon, size: AppSpacing.iconSm, color: ink))
        else
          Icon(icon, size: AppSpacing.iconSm, color: ink),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(text, style: textTheme.bodySmall?.copyWith(color: ink)),
        ),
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
    // Page 11: «نقلة» is one element and the identifier is another, and the
    // identifier is laid out left-to-right on its own. Invisible bidi control
    // characters inside one Arabic string did not survive the renderer - a
    // generated id came out as "#8E)XVT" - so the direction is carried by a
    // widget instead of by a character, and the reference is upper-cased so
    // what a person reads is what support types in.
    final String short = shortRef(id).toUpperCase();
    final TextStyle? style = Theme.of(context).textTheme.labelSmall;
    return Hero(
        tag: 'move-$id',
        child: Material(
            color: AppColors.greenTint,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            // The reference is one shape everywhere and copies in one tap, so a
            // customer can paste it into a message to support instead of
            // reading it out. The # travels with it, which is how support
            // searches for it.
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              onTap: () async {
                final AppLocalizations l10n = AppLocalizations.of(context);
                await Clipboard.setData(ClipboardData(text: '#$short'));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.refCopied)),
                );
              },
              child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // At a large text scale the label and the reference were
                      // 12 pixels wider than the chip and overflowed. The label
                      // gives way first; the reference is the part that must stay
                      // whole.
                      Flexible(
                        child: Text(
                          AppLocalizations.of(context).moveRefLabel,
                          style: style,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text('#$short',
                            style: style?.copyWith(fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ])),
                      ),
                    ],
                  )))));
  }
}
