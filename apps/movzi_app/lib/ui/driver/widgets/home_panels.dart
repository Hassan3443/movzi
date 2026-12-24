import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/money_format.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/job.dart';
import '../../../data/models/wallet.dart';
import '../../../data/state/driver_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/job_card.dart';
import '../../shared/job_status_labels.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/zone_label.dart';
import '../../shared/route_line.dart';
import '../../shared/section_card.dart';
import '../../shared/status_badge.dart';

/// Today, as three numbers, from the earnings endpoint the wallet already uses.
///
/// Nothing here is computed from the loaded list of moves: a driver who worked
/// ten loads and has three on screen must still see ten. When the numbers are
/// not available the card is not drawn at all - a zero would say "you earned
/// nothing", which is a different sentence from "we could not load it".
class DriverDailySummary extends ConsumerWidget {
  const DriverDailySummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<Earnings> today = ref.watch(todayEarningsProvider);

    if (today.hasError) return const SizedBox.shrink();

    return SectionCard(
      title: l10n.dailySummaryTitle,
      child: today.when(
        loading: () => const _SummarySkeleton(),
        error: (Object error, StackTrace stack) => const SizedBox.shrink(),
        data: (Earnings earnings) {
          final int cash = earnings.rows
              .where((EarningsRow row) => row.paymentMethod == 'cod')
              .fold<int>(0, (int sum, EarningsRow row) => sum + row.payout);
          final bool hasCash = earnings.rows.any((EarningsRow row) => row.paymentMethod == 'cod');
          return LayoutBuilder(builder: (context, bounds) {
            final stacked = bounds.maxWidth < 240 ||
                MediaQuery.textScalerOf(context).scale(16) > 21;
            final metrics = <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.dailyEarnings, textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
                  Text(MoneyFormat.egp(earnings.total, arabic: l10n.isArabic),
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                          color: AppColors.deepGreen, fontWeight: FontWeight.w700)),
                ],
              ),
              _Metric(
                label: l10n.dailyMoves,
                value: '${earnings.jobs}',
                icon: Icons.check_circle_outline_rounded,
              ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stacked)
                  Column(spacing: AppSpacing.sm, children: metrics)
                else
                  Row(spacing: AppSpacing.xs, children: [
                    for (final metric in metrics) Expanded(child: metric),
                  ]),
                if (hasCash) ...[
                  const Divider(height: AppSpacing.lg),
                  DetailRow(label: l10n.dailyCash,
                      value: MoneyFormat.egp(cash, arabic: l10n.isArabic)),
                ],
              ],
            );
          });
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xxs,
          children: [
            Icon(icon, size: 18, color: AppColors.greenMid),
            Text(value, style: text.headlineSmall?.copyWith(
                color: AppColors.deepGreen, fontWeight: FontWeight.w700)),
          ],
        ),
      ],
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: widthFactor,
          child: Container(
            height: 14,
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.greenTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
        );
    return Column(children: <Widget>[bar(0.3), bar(0.5), bar(0.4)]);
  }
}

/// The move the driver is on, at the top of home.
///
/// It leads the page whenever there is one: a driver opening the app mid-trip
/// is not looking for a summary of his day, he is looking for the address he is
/// driving to and the one button that moves the job on.
class DriverActiveMoveCard extends StatelessWidget {
  const DriverActiveMoveCard({
    required this.job,
    required this.onOpen,
    this.busy = false,
    super.key,
  });

  final Job job;
  final VoidCallback onOpen;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool arabic = l10n.isArabic;
    final bool toPickup = _headingToPickup(job.status);
    final String destination = toPickup
        ? _place(job, arabic, pickup: true, l10n: l10n)
        : _place(job, arabic, pickup: false, l10n: l10n);
    final String? destinationDetail = toPickup
        ? _detail(job, pickup: true)
        : _detail(job, pickup: false);

    return SectionCard(
      onTap: onOpen,
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              StatusBadge(
                label: jobStatusLabel(l10n, job.status, asDriver: true),
                tone: _tone(job.status),
                icon: jobStatusIcon(job.status),
              ),
              MoveRef(id: job.id),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.nextDestination,
              style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: 2),
          Text(destination,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          if (destinationDetail != null)
            Text(destinationDetail,
                style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (job.scheduledAt != null)
                _Fact(
                  icon: Icons.schedule_rounded,
                  label: CairoDate.dayOrDate(job.scheduledAt!, arabic: arabic),
                ),
              if (job.isCashOnDelivery)
                _Fact(
                  icon: Icons.payments_outlined,
                  label: l10n.collectCashShort(
                      MoneyFormat.egp(job.total, arabic: arabic)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryActionButton(
            label: l10n.continueMove,
            icon: Icons.arrow_forward_rounded,
            busy: busy,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }

  static bool _headingToPickup(JobStatus status) => status == JobStatus.assigned ||
      status == JobStatus.enRoutePickup ||
      status == JobStatus.atPickup;

  static StatusTone _tone(JobStatus status) {
    if (status == JobStatus.delivered) return StatusTone.success;
    if (status == JobStatus.disputed) return StatusTone.danger;
    if (status == JobStatus.cancelled) return StatusTone.neutral;
    return StatusTone.progress;
  }

  static String _place(Job job, bool arabic, {required bool pickup, required AppLocalizations l10n}) {
    final String zone = pickup ? job.pickupLabel(arabic, '') : job.dropoffLabel(arabic, '');
    if (zone.trim().isNotEmpty) return zone;
    return pickup ? l10n.pickupUnavailable : l10n.dropoffUnavailable;
  }

  static String? _detail(Job job, {required bool pickup}) {
    final String? address = (pickup ? job.pickupAddress : job.dropoffAddress)?.trim();
    if (address == null || address.isEmpty) return null;
    return address;
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: AppColors.inkMuted),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
        ),
      ],
    );
  }
}

/// What home says when there is nothing to drive: a way into work that matches
/// whether the driver is actually receiving requests.
class DriverHomeEmpty extends StatelessWidget {
  const DriverHomeEmpty({
    required this.available,
    required this.onSeeRequests,
    required this.onStartReceiving,
    this.hasOffers = false,
    this.offersCount = 0,
    this.busy = false,
    super.key,
  });

  final bool available;
  final bool hasOffers;
  final VoidCallback onSeeRequests;
  final VoidCallback onStartReceiving;
  final bool busy;

  /// How many requests the board is holding, for the count beside the title.
  final int offersCount;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    // One card, one line, one button. The offline case is not drawn here at
    // all: the availability tile above is the control that turns work on, and
    // two cards explaining the same switch was the repetition Hassan cut
    // (section 15). What is left is the fact a driver opens this screen for -
    // is there anything to take - and the way to it.
    final bool offers = available && hasOffers;
    final String title = offers ? l10n.driverOffersTitle : l10n.driverOffersEmptyTitle;
    final String? body = offers ? null : (available ? l10n.homeNoRequestsBody : null);
    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.greenTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
              child: Icon(offers ? Icons.local_shipping_rounded : Icons.hourglass_empty_rounded,
                  color: AppColors.deepGreen),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title,
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (body != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(body,
                        style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
                  ],
                ],
              ),
            ),
            // A count is a fact about the board; a driver reads it before he taps.
            if (offers)
              StatusBadge(label: '$offersCount', tone: StatusTone.success, dense: true),
          ]),
          const SizedBox(height: AppSpacing.sm),
          PrimaryActionButton(
            label: l10n.homeReadyAction,
            icon: Icons.list_alt_rounded,
            busy: busy,
            onPressed: onSeeRequests,
          ),
        ],
      ),
    );
  }
}

/// The route, in one line, for a card that has already said everything else.
class JobRouteLine extends StatelessWidget {
  const JobRouteLine({required this.job, required this.arabic, super.key});

  final Job job;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return RouteInline(
      pickup: job.pickupLabel(arabic, l10n.pickupLabelShort),
      dropoff: job.dropoffLabel(arabic, l10n.dropoffLabelShort),
      arabic: arabic,
    );
  }
}
