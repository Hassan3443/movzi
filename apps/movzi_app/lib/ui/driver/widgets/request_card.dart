import 'package:movzi_app/core/material.dart';

import '../../../core/config/vehicle_classes.dart';
import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/money_format.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/job.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/job_card.dart';
import '../../shared/money_text.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/route_line.dart';
import '../../shared/section_card.dart';
import '../../shared/status_badge.dart';
import '../../shared/zone_label.dart';

/// One request, priced the way a driver decides.
///
/// The old card gave the customer's total, the commission and the net the same
/// weight, then filled the rest with facts that do not change the decision. The
/// net is the headline; the arithmetic moves into an expander for the driver who
/// wants to check it; the route, the time and the load stay visible.
class DriverRequestCard extends StatefulWidget {
  const DriverRequestCard({
    required this.job,
    required this.arabic,
    required this.onAccept,
    required this.onDetails,
    this.busy = false,
    this.intakePaused = false,
    super.key,
  });

  final Job job;
  final bool arabic;
  final VoidCallback onAccept;
  final VoidCallback onDetails;
  final bool busy;

  /// Offers loaded before the driver paused intake stay on screen; they are no
  /// longer new work and stop calling themselves new.
  final bool intakePaused;

  @override
  State<DriverRequestCard> createState() => _DriverRequestCardState();
}

class _DriverRequestCardState extends State<DriverRequestCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final Job job = widget.job;
    final bool arabic = widget.arabic;
    final VehicleClassInfo? vehicle = VehicleCatalog.byCode(job.vehicleCode);
    final int net = job.driverPayout ?? job.total;
    final bool fresh = !widget.intakePaused &&
        CairoDate.now.difference(job.createdAt).inMinutes < 5;
    final int pieces = job.items.fold<int>(0, (int sum, JobItem item) => sum + item.quantity);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.netEarnings,
                      style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
                  MoneyText(net, arabic: arabic,
                      style: text.headlineSmall?.copyWith(
                          color: AppColors.deepGreen, fontWeight: FontWeight.w700)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  MoveRef(id: job.id),
                  if (fresh) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    StatusBadge(label: l10n.requestNew, tone: StatusTone.success, dense: true),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          RouteStack(
            pickup: job.pickupLabel(arabic, l10n.pickupLabelShort),
            dropoff: job.dropoffLabel(arabic, l10n.dropoffLabelShort),
          ),
          const Divider(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (job.distanceKm != null)
                _Fact(
                    icon: Icons.straighten_rounded,
                    text: MoneyFormat.distanceKm(job.distanceKm!, arabic: arabic)),
              _Fact(
                icon: Icons.schedule_rounded,
                text: job.scheduledAt == null
                    ? l10n.whenNow
                    : CairoDate.dayOrDate(job.scheduledAt!, arabic: arabic),
              ),
              _Fact(
                icon: Icons.payments_outlined,
                text: job.isCashOnDelivery ? l10n.payCashShort : l10n.payOnlineShort,
              ),
              if (vehicle != null)
                _Fact(
                    icon: Icons.local_shipping_outlined,
                    text: vehicle.name(arabic: arabic)),
              if (job.needsLoadingHelp)
                _Fact(icon: Icons.people_outline, text: arabic ? 'مطلوب مساعد تحميل' : 'Loading helper needed'),
              if (job.stairsFloors > 0)
                _Fact(icon: Icons.stairs_outlined, text: arabic ? 'سلالم · ${job.stairsFloors} دور' : 'Stairs · ${job.stairsFloors} floors'),
              if (pieces > 0)
                _Fact(
                    icon: Icons.inventory_2_outlined,
                    text: l10n.piecesCount('$pieces')),
            ],
          ),
          if (_open) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.offWhite,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.fareDetails,
                      style: text.labelMedium?.copyWith(color: AppColors.deepGreen)),
                  const SizedBox(height: AppSpacing.xxs),
                  DetailRow(
                      label: l10n.tripTotal,
                      value: MoneyFormat.egp(job.total, arabic: arabic)),
                  if (job.commission != null)
                    DetailRow(
                        label: l10n.platformCommission,
                        value: MoneyFormat.signedEgp(-job.commission!.abs(), arabic: arabic)),
                  DetailRow(
                    label: l10n.netEarnings,
                    value: MoneyFormat.egp(net, arabic: arabic),
                    emphasized: true,
                  ),
                  if (job.notes != null && job.notes!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(job.notes!.trim(),
                        style: text.bodySmall),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(builder: (context, bounds) {
            final accept = PrimaryActionButton(
              label: l10n.acceptMove,
              icon: Icons.check_rounded,
              tone: ActionTone.lime,
              busy: widget.busy,
              onPressed: widget.onAccept,
            );
            final details = PrimaryActionButton(
              label: l10n.requestDetails,
              tone: ActionTone.quiet,
              onPressed: () {
                setState(() => _open = !_open);
                widget.onDetails();
              },
            );
            if (bounds.maxWidth < 260 || MediaQuery.textScalerOf(context).scale(16) > 20) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.xs, children: [accept, details]);
            }
            return Row(spacing: AppSpacing.xs, children: [
              Expanded(flex: 3, child: accept),
              Expanded(flex: 2, child: details),
            ]);
          }),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: AppColors.inkMuted),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
        ),
      ],
    );
  }
}
