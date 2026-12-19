import '../shared/bidi.dart';
import 'dart:async';
import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/zones_controller.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../shared/tracking_map.dart';
import '../shared/zone_label.dart';
import '../shared/vehicle_class_icon.dart';
import '../shared/money_text.dart';

import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';

import '../shared/job_status_labels.dart';
import '../shared/primary_action_button.dart';

import '../shared/brand_mark.dart';
import 'request/request_flow_screen.dart';
import 'tracking_screen.dart';

/// Which live move takes the hero. One rule, predictable from the phone: the move
/// that has gone furthest along wins, and the newest breaks a tie (the list arrives
/// newest-first, so the tie-break is just the list order). When nothing has been
/// accepted the hero falls back to the newest move still waiting for a driver, and the
/// eyebrow calls it a request.
///
/// Top level, and used by both the card and the refresh timer, so the move being
/// refreshed is always the move being drawn.
const List<JobStatus> _heroOrder = <JobStatus>[
  JobStatus.delivered,
  JobStatus.inTransit,
  JobStatus.atDropoff,
  JobStatus.loaded,
  JobStatus.atPickup,
  JobStatus.enRoutePickup,
  JobStatus.assigned,
];

Job? heroMoveOf(JobListState jobs) {
  Job? best;
  int bestRank = _heroOrder.length;
  for (final Job job in jobs.active) {
    final int rank = _heroOrder.indexOf(job.status);
    if (rank >= 0 && rank < bestRank) {
      best = job;
      bestRank = rank;
    }
  }
  return best ?? jobs.offered.firstOrNull;
}

class ShipperHomeScreen extends ConsumerStatefulWidget {
  const ShipperHomeScreen({this.visible = true, this.onOpenHistory, super.key});

  final bool visible;
  final VoidCallback? onOpenHistory;

  @override
  ConsumerState<ShipperHomeScreen> createState() => _ShipperHomeScreenState();
}

class _ShipperHomeScreenState extends ConsumerState<ShipperHomeScreen> {
  Timer? _updates;
  @override
  void dispose() {
    _updates?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _updates = Timer.periodic(AppContent.tracking, (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true || !widget.visible) return;
      final state = ref.read(shipperJobsProvider);
      if (state.loading || state.loadingMore) return;
      // The card and the timer ask the same question, through the same function: which
      // move is the hero. They used to disagree - the card ranked by stage, the timer
      // took the first active row - so the timer could refresh a move nobody was
      // looking at and leave the card showing yesterday's status (audit page 5).
      final Job? hero = heroMoveOf(state);
      // Live moves only, merged into the pages already loaded: a long history no longer
      // turns the timer off.
      ref.read(shipperJobsProvider.notifier).refreshLive();
      if (hero != null && hero.hasDriver) ref.invalidate(jobTrackProvider(hero.id));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(shipperJobsProvider.notifier).refresh();
    });
  }

  Future<void> _openRequestFlow() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const RequestFlowScreen(),
      ),
    );
    if (mounted) {
      await ref.read(shipperJobsProvider.notifier).refresh();
    }
  }

  Future<void> _track(Job job) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id)));
    if (mounted) await ref.read(shipperJobsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final jobs = ref.watch(shipperJobsProvider);
    final current = heroMoveOf(jobs);
    // آخر النقلات is history, so it holds only moves that are over. A move
    // still being searched for used to land here whenever a second live move
    // took the hero, and the row then read "يبحث عن سائق" under a heading that
    // promises finished work.
    final recent = jobs.jobs
        .where((job) => job.status.isTerminal && job.id != current?.id)
        .take(AppContent.recentMoves);
    final text = Theme.of(context).textTheme;
    final refresh = ref.read(shipperJobsProvider.notifier).refresh;
    // A wide window composes: the move's facts sit beside the map instead of
    // stacked under a map that has been stretched into a letterbox band.
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final Widget heroBand =                 Container(
                    decoration: const BoxDecoration(
                        color: AppColors.deepGreen,
                        borderRadius:
                            BorderRadius.vertical(bottom: Radius.circular(AppSpacing.radiusLg))),
                    child: SafeArea(
                        bottom: false,
                        child: Center(
                            child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: AppWide.shell),
                                child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
                            child:
                                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Row(children: [
                                const Flexible(
                                    child: MovziLockup(height: AppSpacing.mark)),
                                const SizedBox(width: AppSpacing.sm),
                                const Spacer(),
                                if (current != null)
                                  // At a large text scale the lockup and the pill
                                  // together were 50 pixels wider than the row.
                                  Flexible(
                                    child: _HeaderAction(
                                        label: l.newMove, onPressed: _openRequestFlow),
                                  ),
                              ]),
                              const SizedBox(height: AppSpacing.md),
                              if (!jobs.loadedOnce && jobs.error == null)
                                const SkeletonList(rows: 1)
                              else if (current != null) ...[
                                // A move nobody has accepted yet is a request, not a
                                // move in hand; the eyebrow said otherwise.
                                Text(
                                    current.status == JobStatus.requested
                                        ? l.requestedMove
                                        : l.activeMove,
                                    style:
                                        text.labelMedium?.copyWith(color: AppColors.onDarkMuted)),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(jobStatusLabel(l, current.status),
                                    style: text.headlineMedium?.copyWith(color: AppColors.onDark)),
                                if (!current.hasDriver) ...[
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(l.awaitingDriverBody,
                                      style: text.bodySmall
                                          ?.copyWith(color: AppColors.onDarkMuted)),
                                ],
                                const SizedBox(height: AppSpacing.md),
                                // The map is a fact about a driver on the road. While
                                // the move is still looking for one it drew a band that
                                // took most of the phone and pushed the one fact that
                                // matters - that the request is waiting - off screen
                                // (audit page 3). The card leads while searching; the
                                // map joins it once somebody is driving.
                                // Wide: the map is the top of the column and the trip's
                                // facts sit under it, so the eye goes map, then the
                                // number, then the button - and the button is as wide as
                                // its column rather than the page (audit page 5).
                                if (wide) ...[
                                  if (current.hasDriver) ...[
                                    _RoutePreview(job: current, mapHeight: AppWide.map),
                                    const SizedBox(height: AppSpacing.md),
                                  ],
                                  Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: _moveCard(context, l, current, text)),
                                ]
                                else ...[
                                  ..._moveCard(context, l, current, text),
                                  if (current.hasDriver) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    _RoutePreview(job: current),
                                  ],
                                ],
                                // A second live move is a fact, not a row in the
                                // history: say how many are running and let the tap
                                // open the live list.
                                if (jobs.active.length + jobs.offered.length > 1) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  TextButton(
                                    onPressed: widget.onOpenHistory,
                                    child: Text(
                                      l.liveMovesCount(
                                          '${jobs.active.length + jobs.offered.length}'),
                                      style: text.bodySmall?.copyWith(color: AppColors.lime),
                                    ),
                                  ),
                                ],
                              ] else if (jobs.loadedOnce) ...[
                                const Row(children: [
                                  Icon(Icons.trip_origin_rounded, color: AppColors.onDarkMuted),
                                  Expanded(child: Divider(color: AppColors.onDarkMuted)),
                                  VehicleClassIcon(
                                      code: 'V2',
                                      size: AppSpacing.document,
                                      color: AppColors.onDarkMuted),
                                  Expanded(child: Divider(color: AppColors.onDarkMuted)),
                                  Icon(Icons.location_on, color: AppColors.onDarkMuted)
                                ]),
                                Text(l.moveNow,
                                    style: text.displaySmall?.copyWith(color: AppColors.onDark)),
                                const SizedBox(height: AppSpacing.xs),
                                Text(l.startHint,
                                    style:
                                        text.bodyLarge?.copyWith(color: AppColors.onDarkMuted)),
                                const SizedBox(height: AppSpacing.lg),
                                PrimaryActionButton(
                                    label: l.newMove,
                                    icon: Icons.add,
                                    tone: ActionTone.lime,
                                    onPressed: _openRequestFlow),
                              ],
                            ]))))));
    final Widget historySection =                 // Same grid as the hero above: the list keeps the page's
                // leading edge instead of centring itself in its own box.
                WidePage(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: WideColumn(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (jobs.error != null)
                        ErrorView(message: errorMessage(context, jobs.error!), onRetry: refresh),
                      if (recent.isNotEmpty) ...[
                        Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(l.recentMoves, style: text.titleLarge),
                              TextButton(onPressed: widget.onOpenHistory, child: Text(l.seeAll))
                            ]),
                        for (final job in recent) ...[
                          InkWell(
                              onTap: () => _track(job),
                              child: Container(
                                  // Two lines of text came to 43: a row the thumb
                                  // aims at is held at 48 like every other control.
                                  constraints: const BoxConstraints(minHeight: 48),
                                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                                  child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Text(_route(job, l), style: text.titleMedium),
                                        const SizedBox(height: AppSpacing.xs),
                                        Wrap(
                                            alignment: WrapAlignment.spaceBetween,
                                            spacing: AppSpacing.xs,
                                            children: [
                                              Text(jobStatusLabel(l, job.status),
                                                  style: text.labelMedium?.copyWith(
                                                      color: jobStatusColor(job.status))),
                                              Text(
                                                  CairoDate.dayOrDate(job.createdAt,
                                                      arabic: l.isArabic),
                                                  style: text.bodySmall),
                                              MoneyText(job.total, arabic: l.isArabic)
                                            ]),
                                      ]))),
                          const Divider(),
                        ]
                      ] else if (jobs.isEmpty) ...[
                        Text(l.howItWorksTitle, style: text.titleLarge),
                        for (final step in [l.howItWorks1, l.howItWorks2, l.howItWorks3].indexed)
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                  backgroundColor: AppColors.greenTint,
                                  child: Text('${step.$1 + 1}')),
                              title: Text(step.$2)),
                      ],
                    ])));
    return Scaffold(
        body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
                // The shell's bar floats over this list, so the list ends above
                // it instead of running underneath the last row.
                padding: const EdgeInsets.only(bottom: AppSpacing.navBarHeight),
                physics: const AlwaysScrollableScrollPhysics(),
                children: wide
                    ? <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              // While the move is still a search there is no map worth
                              // drawing, so the request takes the leading column and the
                              // history sits beside it instead of under a band that had
                              // been stretched across 1440 (audit page 5).
                              Expanded(flex: 5, child: heroBand),
                              const SizedBox(width: AppSpacing.lg),
                              Expanded(flex: 6, child: historySection),
                            ],
                          ),
                        ),
                      ]
                    : <Widget>[heroBand, historySection])));
  }

  /// The move's own facts: route, distance and pay, who is driving, and the
  /// action. Phone stacks it under the map; a wide window puts it beside it.
  List<Widget> _moveCard(
      BuildContext context, AppLocalizations l, Job current, TextTheme text) {
    return <Widget>[
      Text(_route(current, l), style: text.titleLarge?.copyWith(color: AppColors.onDark)),
      const SizedBox(height: AppSpacing.md),
      // The facts a shipper waiting on a driver actually checks: how far, how
      // much, and how it is paid.
      _HeroFacts(job: current),
      const SizedBox(height: AppSpacing.md),
      // No driver yet means no driver row: an empty "the driver will appear here" line
      // reads as a loading failure and takes the room the price and the two addresses
      // need. The waiting sentence is in the eyebrow above instead.
      if (current.hasDriver)
        Row(children: [
          const Icon(Icons.person_outline_rounded, color: AppColors.onDarkMuted),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
              child: Text(current.driverName ?? l.driverLabel,
                  style: text.bodyLarge?.copyWith(color: AppColors.onDark))),
          if ((current.driverPhone ?? '').isNotEmpty)
            IconButton(
              tooltip: l.callDriver,
              onPressed: () => launchUrl(Uri.parse('tel:${current.driverPhone}')),
              icon: const Icon(Icons.call_rounded, color: AppColors.lime),
            ),
        ]),
      // At the door the number the shipper needs is the code the receiver reads out.
      if (current.otpCode != null && current.otpCode!.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: AppColors.onDark.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
          child: Row(children: [
            const Icon(Icons.pin_outlined, color: AppColors.lime),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
                child: Text(l.handoverCode,
                    style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted))),
            Text(isolateValue(current.otpCode!),
                style: text.titleLarge?.copyWith(color: AppColors.onDark, letterSpacing: 4)),
          ]),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      PrimaryActionButton(
          label: l.viewTracking,
          icon: Icons.near_me_rounded,
          tone: ActionTone.lime,
          onPressed: () => _track(current)),
    ];
  }

  String _route(Job job, AppLocalizations l) => [
        job.pickupLabel(l.isArabic, l.pickupLabelShort),
        job.dropoffLabel(l.isArabic, l.dropoffLabelShort)
      ].map(isolateValue).join(l.isArabic ? ' إلى ' : ' to ');
}

class _RoutePreview extends ConsumerWidget {
  const _RoutePreview({required this.job, this.mapHeight = AppSpacing.mapHero});
  final Job job;

  /// A wide window has the height to show the route properly; the phone keeps
  /// the band it has room for.
  final double mapHeight;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zones = job.pickupLat == null || job.dropoffLat == null
        ? ref.watch(zonesProvider).valueOrNull
        : null;
    final pickup = job.pickupPoint(zones), dropoff = job.dropoffPoint(zones);
    final points = job.hasDriver ? ref.watch(jobTrackProvider(job.id)).valueOrNull : null;
    final l = AppLocalizations.of(context);
    if (pickup == null && dropoff == null) {
      return Text(l.mapMissing,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted));
    }
    final TextStyle? caption = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: AppColors.onDarkMuted);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: TrackingMap(
              track: points ?? const [],
              pickup: pickup,
              dropoff: dropoff,
              height: mapHeight,
              semanticLabel: (job.pickupAddress?.trim().isNotEmpty ?? false) &&
                      (job.dropoffAddress?.trim().isNotEmpty ?? false)
                  ? l.mapRouteDescription(
                      job.pickupAddress!.trim(), job.dropoffAddress!.trim())
                  : null)),
      const SizedBox(height: AppSpacing.xs),
      Row(children: <Widget>[
        const Icon(Icons.route_rounded, size: AppSpacing.iconSm, color: AppColors.onDarkMuted),
        const SizedBox(width: AppSpacing.xxs),
        Expanded(child: Text(l.routeHint, style: caption)),
      ])
    ]);
  }
}

/// The header's one action. It is a control, not a word: a bordered pill that
/// sits at the same weight as the wordmark instead of floating as bare text.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // The pill's own height came out at 38: a label and a 16pt mark with a
    // little air. The touch target is the thing a thumb has to find, so the
    // pill is held at the 48 the accessibility pass asks for and the label
    // centres inside it.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      child: Material(
        color: Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: AppColors.onDark.withAlpha(70))),
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.add_rounded, size: AppSpacing.iconSm, color: AppColors.onDark),
                const SizedBox(width: AppSpacing.xxs),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelLarge?.copyWith(color: AppColors.onDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three facts across the hero, divided by hairlines so they read as one strip
/// rather than three loose lines.
class _HeroFacts extends StatelessWidget {
  const _HeroFacts({required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final km = job.distanceKm;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: AppColors.onDark.withAlpha(40)),
        ),
      ),
      child: Row(children: <Widget>[
        if (km != null) ...[
          Expanded(
              child: _Fact(
                  label: l.distanceLabel,
                  value: l.isArabic
                      ? '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} كم'
                      : '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} km')),
          const _Rule(),
        ],
        Expanded(
            child: _Fact(
                label: l.totalLabel,
                value: MoneyFormat.egp(job.total, arabic: l.isArabic),
                // Read as one value: "٨٥٠ ج.م" spoken as a number and a currency,
                // not as a number, a pause and two letters (audit page 12).
                spoken: MoneyFormat.spoken(job.total, arabic: l.isArabic))),
        const _Rule(),
        Expanded(
            child: _Fact(
                label: l.paymentMethod,
                value: job.isCashOnDelivery ? l.payCashShort : l.payOnlineShort)),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.spoken});
  final String label;
  final String value;

  /// How a screen reader should say the value, when the printed form is not what
  /// should be heard: a price reads as "850 جنيه مصري" rather than "850 ج.م".
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: ${spoken ?? value}',
      excludeSemantics: spoken != null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(label,
            style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.xxs),
        Text(value,
            style: text.titleMedium?.copyWith(color: AppColors.onDark),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();
  @override
  Widget build(BuildContext context) {
    return Container(
        width: 1,
        height: AppSpacing.lg,
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        color: AppColors.onDark.withAlpha(40));
  }
}
