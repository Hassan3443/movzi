import '../shared/bidi.dart';
import 'dart:async';
import 'package:movzi_app/core/material.dart';

import '../shared/section_card.dart';
import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatting/plural.dart';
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
import '../shared/help_center_screen.dart';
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
    // What is on the road, and what is still looking for a driver. A disputed
    // move is neither: it is finished work under review, and counting it as
    // running made one live move look like two.
    final int running = jobs.active
        .where((Job job) => job.status != JobStatus.disputed && job.status != JobStatus.cancelled)
        .length;
    final int waiting = jobs.offered.length;
    final text = Theme.of(context).textTheme;
    final refresh = ref.read(shipperJobsProvider.notifier).refresh;
    // A wide window composes: the move's facts sit beside the map instead of
    // stacked under a map that has been stretched into a letterbox band.
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    // Nothing to show yet: no move, no history. The band is given the height of
    // the screen instead of leaving two thirds of a phone white under a header -
    // the "large header followed by unused space" Hassan called out (section 5).
    final bool bare = current == null &&
        recent.isEmpty &&
        jobs.loadedOnce &&
        jobs.error == null &&
        !wide;
    final double bareHeight =
        MediaQuery.sizeOf(context).height - AppSpacing.navBarHeight;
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
                                Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    // On the bare screen the band is the whole
                                    // page, so its content sits in the middle of
                                    // it instead of at the top with a field of
                                    // green under it.
                                    mainAxisAlignment: bare
                                        ? MainAxisAlignment.center
                                        : MainAxisAlignment.start,
                                    children: [
                              Row(children: [
                                const Flexible(
                                    child: MovziLockup(height: AppSpacing.mark)),
                                // The corner booking pill is gone: the action
                                // lives in the middle of the bar, where a thumb
                                // reaches it and where it is the same on every
                                // destination (Hassan, section 2).
                                const Spacer(),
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
                                  // The phone keeps the band for the one thing it is
                                  // for - where the move is and what to do next - and
                                  // the facts move onto the page under it, on white.
                                  // A full-height dark card made the app feel like a
                                  // splash screen with a button in it.
                                  const SizedBox(height: AppSpacing.md),
                                  PrimaryActionButton(
                                      label: l.viewTracking,
                                      icon: Icons.near_me_rounded,
                                      tone: ActionTone.lime,
                                      onPressed: () => _track(current)),
                                ],
                                // A second live move is a fact, not a row in the
                                // history: say how many are on the road and how many
                                // are still looking for a driver, and let the tap open
                                // the list that holds them.
                                if (running + waiting > 1) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  TextButton(
                                    onPressed: widget.onOpenHistory,
                                    child: Text(
                                      // Arabic changes the word for the count, not
                                      // just the digit: «عندك نقلتين شغالين دلوقتي», not
                                      // «عندك 2 نقلات جارية», which reads translated.
                                      _liveMovesLabel(l, running: running, waiting: waiting),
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
                                const SizedBox(height: AppSpacing.lg),
                                PrimaryActionButton(
                                    label: l.newMove,
                                    icon: Icons.add,
                                    tone: ActionTone.lime,
                                    onPressed: _openRequestFlow),
                                // One line to the help centre, not the tutorial
                                // that used to sit here: the steps belong where
                                // someone looks when they are stuck, and the
                                // home screen is where they book (Hassan,
                                // section 5).
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: () => Navigator.of(context).push<void>(
                                      MaterialPageRoute<void>(
                                          builder: (_) => const HelpCenterScreen()),
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.onDarkMuted,
                                      minimumSize: const Size(48, 48),
                                    ),
                                    child: Text(l.helpCenter),
                                  ),
                                ),
                              ],
                            ]))))));
    // What the customer checks while a move is running, on white: the route on the
    // map, the driver, the number to hand over, and the three facts about the move.
    final Widget detailsSection = WidePage(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
        child: WideColumn(
            child: current == null
                ? const SizedBox.shrink()
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    if (current.hasDriver) ...[
                      _RoutePreview(job: current),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    ..._moveDetails(context, l, current, text),
                  ])));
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
                    : <Widget>[
                        if (bare) SizedBox(height: bareHeight, child: heroBand) else heroBand,
                        detailsSection,
                        historySection,
                      ])));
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
      // At the door the number the shipper needs is the code the receiver reads
      // out - and only then. A finished move has nothing left to hand over.
      if (current.otpCode != null &&
          current.otpCode!.isNotEmpty &&
          !current.status.isTerminal &&
          current.status.index >= JobStatus.inTransit.index &&
          current.status.index <= JobStatus.atDropoff.index) ...[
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

  /// The move's facts, as cards on the page rather than lines inside the band.
  List<Widget> _moveDetails(
      BuildContext context, AppLocalizations l, Job current, TextTheme text) {
    return <Widget>[
      SectionCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
          Text(_route(current, l), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpacing.sm),
          _HeroFacts(job: current, onLight: true),
        ]),
      ),
      if (current.hasDriver) ...[
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          child: Row(children: <Widget>[
            const Icon(Icons.person_outline_rounded, color: AppColors.inkMuted),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(current.driverName ?? l.driverLabel, style: text.bodyLarge)),
            if ((current.driverPhone ?? '').isNotEmpty)
              IconButton(
                tooltip: l.callDriver,
                onPressed: () => launchUrl(Uri.parse('tel:${current.driverPhone}')),
                icon: const Icon(Icons.call_rounded, color: AppColors.deepGreen),
              ),
          ]),
        ),
      ],
      // At the door the number the customer needs is the code the receiver
      // reads out, and nowhere else: a finished or cancelled move has nothing
      // left to hand over (Hassan, sections 7 and 18).
      if (current.otpCode != null &&
          current.otpCode!.isNotEmpty &&
          !current.status.isTerminal &&
          current.status.index >= JobStatus.inTransit.index &&
          current.status.index <= JobStatus.atDropoff.index) ...[
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          child: Row(children: <Widget>[
            const Icon(Icons.pin_outlined, color: AppColors.deepGreen),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
                child: Text(l.handoverCode,
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted))),
            Text(isolateValue(current.otpCode!),
                style: text.titleLarge?.copyWith(color: AppColors.deepGreen, letterSpacing: 4)),
          ]),
        ),
      ],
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
    // On the page, not in the band: the caption used to be written in the colour
    // for dark green, which on a white page is a faint grey line nobody can read.
    final TextStyle? caption =
        Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted);
    // One card for the map and its caption: the caption used to float on the page
    // between the map and the facts, belonging to neither.
    return SectionCard(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
        const Icon(Icons.route_rounded, size: AppSpacing.iconSm, color: AppColors.inkMuted),
        const SizedBox(width: AppSpacing.xxs),
        Expanded(child: Text(l.routeHint, style: caption)),
      ])
    ]));
  }
}

/// Three facts across the hero, divided by hairlines so they read as one strip
/// rather than three loose lines.
class _HeroFacts extends StatelessWidget {
  const _HeroFacts({required this.job, this.onLight = false});

  final Job job;

  /// On the page the facts sit on white; inside the band they sit on dark green. One
  /// widget, two surfaces, so the three values cannot drift apart between them.
  final bool onLight;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final km = job.distanceKm;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(
              color: onLight ? AppColors.divider : AppColors.onDark.withAlpha(40)),
        ),
      ),
      child: Row(children: <Widget>[
        if (km != null) ...[
          Expanded(
              child: _Fact(
                  onLight: onLight,
                  label: l.distanceLabel,
                  value: l.isArabic
                      ? '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} كم'
                      : '${km.toStringAsFixed(km.truncateToDouble() == km ? 0 : 1)} km')),
          _Rule(onLight: onLight),
        ],
        Expanded(
            child: _Fact(
                onLight: onLight,
                label: l.totalLabel,
                value: MoneyFormat.egp(job.total, arabic: l.isArabic),
                // Read as one value: "٨٥٠ ج.م" spoken as a number and a currency,
                // not as a number, a pause and two letters (audit page 12).
                spoken: MoneyFormat.spoken(job.total, arabic: l.isArabic))),
        _Rule(onLight: onLight),
        Expanded(
            child: _Fact(
                onLight: onLight,
                label: l.paymentMethod,
                value: job.isCashOnDelivery ? l.payCashShort : l.payOnlineShort)),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.spoken, this.onLight = false});
  final bool onLight;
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
            style: text.bodySmall
                ?.copyWith(color: onLight ? AppColors.inkMuted : AppColors.onDarkMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.xxs),
        Text(value,
            style: text.titleMedium
                ?.copyWith(color: onLight ? AppColors.ink : AppColors.onDark),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({this.onLight = false});
  final bool onLight;
  @override
  Widget build(BuildContext context) {
    return Container(
        width: 1,
        height: AppSpacing.lg,
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        color: onLight ? AppColors.divider : AppColors.onDark.withAlpha(40));
  }
}

/// The live-move count in the shape the language wants it.
///
/// Two facts, said as two facts: how many moves are on the road, and how many are
/// still looking for a driver. Adding them into one number claimed a move that
/// nobody had accepted yet was «شغالة», which is not what the customer sees when
/// they open it.
String _liveMovesLabel(AppLocalizations l, {required int running, required int waiting}) {
  final String onTheRoad = '$running';
  final String stillLooking = '$waiting';
  return <String>[
    if (running > 0)
      pluralAr(
        running,
        zero: l.liveMovesZero,
        one: l.liveMovesOne,
        two: l.liveMovesTwo,
        few: l.liveMovesFew(onTheRoad),
        many: l.liveMovesMany(onTheRoad),
        other: l.liveMovesOther(onTheRoad),
      ),
    if (waiting > 0)
      pluralAr(
        waiting,
        zero: l.waitingMovesZero,
        one: l.waitingMovesOne,
        two: l.waitingMovesTwo,
        few: l.waitingMovesFew(stillLooking),
        many: l.waitingMovesMany(stillLooking),
        other: l.waitingMovesOther(stillLooking),
      ),
  ].join(l.isArabic ? '، و' : ', and ');
}
