import '../shared/job_card.dart';
import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/models/zone.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/zones_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_status_labels.dart';
import '../shared/primary_action_button.dart';
import '../shared/bidi.dart';
import '../shared/desktop_patterns.dart';
import '../shared/wide_page.dart';
import '../shared/zone_label.dart';
import '../shared/section_card.dart';
import '../shared/stage_tracker.dart';
import '../shared/tracking_map.dart';
import 'delivery_confirmation_screen.dart';
import 'rebook.dart';

/// The shipper's live view of one move: where the van is, what state the job
/// is in, the code the receiver will give at the door, and the way out if
/// something goes wrong.
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // One refresh every twenty seconds while this screen is open. The driver
    // pings more often than that; the shipper does not need every point, and
    // a tighter poll would drain the customer's battery for no gain.
    _poll = Timer.periodic(AppContent.tracking, (_) {
      if (!mounted) {
        return;
      }
      ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
      ref.invalidate(jobTrackProvider(widget.jobId));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _call(String phone) async {
    final Uri uri = Uri(scheme: 'tel', path: phone);
    final bool launched = await launchUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).errUnknown)),
      );
    }
  }

  /// Cancelling is the one action here that cannot be undone, so the dialog
  /// asks for the reason the driver will read and refuses to confirm without
  /// one - the same rule as the dispute, for the same reason: someone acts on
  /// what is written there.
  Future<void> _cancel(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _CancelDialog(job: job, l10n: l10n),
    );
    if (reason == null || !mounted) return;
    final Job? updated = await ref
        .read(jobDetailProvider(widget.jobId).notifier)
        .cancel(reason);
    if (updated != null) {
      ref.read(shipperJobsProvider.notifier).replace(updated);
    }
  }

  /// A new booking that starts from this one: same route, same goods, same
  /// receiver, and a price to earn again.
  void _rebook(Job job, {int step = 0}) =>
      rebookJob(context, ref, job, step: step);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l10n.trackingTitle),
              const SizedBox(width: AppSpacing.sm),
              MoveRef(id: widget.jobId)
            ])),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
              ref.invalidate(jobTrackProvider(widget.jobId));
            },
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
        ],
      ),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) {
          final AsyncValue<List<JobLocation>> track = ref.watch(jobTrackProvider(widget.jobId));
          // The last refresh failed, so what is below is the last confirmed state,
          // not the current one.
          final DateTime? stale =
              ref.watch(jobDetailProvider(widget.jobId).notifier).staleSince;
          void refreshAll() {
            ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
            ref.invalidate(jobTrackProvider(widget.jobId));
          }

          // The summary is the receipt for the move: an address, a time, a way to
          // pay, a price. Half of it filled in reads as a bug in the booking, so a
          // missing core fact gets said out loud with a way to fetch it again
          // instead of leaving empty rows to be guessed at.
          // The price has its own state in the card's trailing slot ("still being
          // worked out" instead of a confident zero), so this covers the facts
          // that would otherwise leave an empty row: where from, where to, when.
          final bool detailsComplete =
              (job.pickupAddress?.trim().isNotEmpty ?? false) &&
                  (job.dropoffAddress?.trim().isNotEmpty ?? false);
          final AsyncValue<List<Zone>> zones = ref.watch(zonesProvider);
          final List<JobLocation> points = track.valueOrNull ?? const <JobLocation>[];
          // Three different facts, kept apart: when the order last changed
          // (the header), where the driver was last seen (below), and whether
          // this screen is still hearing from the server (the sync line).
          final DateTime? lastSync =
              ref.watch(jobDetailProvider(widget.jobId).notifier).lastSyncAt;
          final bool positionOld = points.isNotEmpty &&
              CairoDate.now.difference(points.last.at) > AppContent.trackStaleAfter;

          final List<Widget> blocks = <Widget>[
                _StatusHeader(job: job),
                // The receiver's code, on the customer's own screen, before the
                // map: it is the one thing they have to hand over at the door,
                // and until now it lived only in the driver's flow.
                // Only while the code can still be used: a completed or
                // cancelled move has nothing to hand over, and the code is not
                // shown anywhere a shared link could reach.
                if ((job.otpCode ?? '').isNotEmpty &&
                    !job.status.isTerminal &&
                    job.cancelledAt == null &&
                    // The code is a door secret, not a booking detail. It was on this
                    // screen from the moment a driver was being searched for, hours
                    // before anyone could use it, which taught the customer that it is
                    // ordinary information. It appears when the van is on its way to
                    // the door, and not one stage earlier.
                    job.status.index >= JobStatus.inTransit.index &&
                    // At the door the older card below takes over: two copies of
                    // the same four digits on one screen is how a customer reads
                    // out the wrong one.
                    job.status.index < JobStatus.atDropoff.index) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  SectionCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(l10n.deliveryCodeTitle,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.inkMuted)),
                              Text(
                                job.otpCode!,
                                textDirection: TextDirection.ltr,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: AppSpacing.codeTracking,
                                ),
                              ),
                              Text(l10n.deliveryCodeHint,
                                  style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        // A keypad, not the Material "password" icon: that one is
                        // literally three asterisks and a rule, which reads as a
                        // redacted value rather than as four digits to read out.
                        const Icon(Icons.dialpad_rounded,
                            size: AppSpacing.iconLg, color: AppColors.deepGreen),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                // The card is the map; its heading said "تابع النقلة", which is
                // what the screen is already called. The caption under the map
                // does the identifying, and the lines below it say what state
                // the driver's position is in.
                // A finished move has no van to watch. On a completed, cancelled
                // or disputed job the map, the driver's last position, the
                // staleness warning and the refresh control all go: they are
                // live-tracking furniture, and on a receipt they read as "your
                // driver is still moving" long after the goods arrived. The
                // actions below are outside this card, so nothing a customer
                // still needs leaves with it.
                if (job.status.isActive && job.status != JobStatus.delivered)
                SectionCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TrackingMap(
                        // Wide, the map is the screen: it takes the window's
                        // height beside the status column instead of sitting in a
                        // 240 band with dead space under it.
                        height: wide ? 460 : 240,
                        track: points,
                        pickup: job.pickupPoint(zones.valueOrNull),
                        dropoff: job.dropoffPoint(zones.valueOrNull),
                        driverPosition:
                            points.isEmpty ? null : LatLng(points.last.lat, points.last.lng),
                        // A map is a picture to a screen reader. The two
                        // addresses are what the picture is of, so they are the
                        // description.
                        semanticLabel: (job.pickupAddress?.trim().isNotEmpty ?? false) &&
                                (job.dropoffAddress?.trim().isNotEmpty ?? false)
                            ? l10n.mapRouteDescription(
                                job.pickupAddress!.trim(), job.dropoffAddress!.trim())
                            : null,
                        // The fallback's «جرّب تاني» re-fetches the move, which is
                        // the same thing the refresh control above does. Without it
                        // the fallback would be a message with no way out.
                        onRetry: () =>
                            ref.read(jobDetailProvider(widget.jobId).notifier).refresh()),
                    const SizedBox(height: AppSpacing.xs),
                    Row(children: <Widget>[
                      const Icon(Icons.route_rounded,
                          size: AppSpacing.iconSm, color: AppColors.inkMuted),
                      const SizedBox(width: AppSpacing.xxs),
                      Expanded(
                        child: Text(l10n.routeHint,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.inkMuted)),
                      ),
                    ]),
                    if (track.hasError) ...[
                      Text(l10n.trackFailed,
                          style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.danger)),
                      TextButton.icon(
                          onPressed: () => ref.invalidate(jobTrackProvider(widget.jobId)),
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(l10n.retry)),
                    ] else if (points.isEmpty && track.isLoading)
                      const LoadingView()
                    else if (points.isEmpty &&
                        job.status != JobStatus.delivered &&
                        job.status != JobStatus.completed)
                      // Once the trip is closed the driver will never send his
                      // position again; the line would wait forever. A cancelled
                      // or expired move says that it stopped, because "the driver
                      // has not sent his location yet" describes a live trip.
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          job.status == JobStatus.cancelled
                              ? l10n.trackCancelledNoMap
                              : job.status == JobStatus.expired
                                  ? l10n.trackExpiredNoMap
                                  // A search with no driver on it must not say the
                                  // driver has not sent his location: that sentence
                                  // invents a driver and makes the customer wait for
                                  // a ping from someone who does not exist yet.
                                  : job.hasDriver
                                      ? l10n.noTrackYet
                                      : l10n.trackAwaitingDriver,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    if (points.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(children: <Widget>[
                        Expanded(
                          child: Text(
                              l10n.lastPositionFrom(
                                  CairoDate.relative(points.last.at, arabic: l10n.isArabic)),
                              style: theme.textTheme.bodySmall?.copyWith(
                                // A position from an hour ago is not the van's
                                // place now, and it should not read like one.
                                color: positionOld ? AppColors.warning : null,
                                fontWeight: positionOld ? FontWeight.w700 : null,
                              )),
                        ),
                        if (positionOld)
                          // The sentence in red already says the position is
                          // old, so the button says only what it does. A long
                          // label here squeezed the sentence to one word a line.
                          TextButton.icon(
                            onPressed: () => ref.invalidate(jobTrackProvider(widget.jobId)),
                            icon: const Icon(Icons.refresh_rounded, size: AppSpacing.iconSm),
                            label: Text(l10n.refresh),
                          ),
                      ]),
                    ],
                  ]),
                ),
                // Wide layout split: everything above stays beside the map,
                // everything below goes into the column next to it.
                const _PaneSplit(),
                const SizedBox(height: AppSpacing.md),
                if (job.hasDriver) ...<Widget>[
                  _DriverCard(job: job, onCall: () => _call(job.driverPhone ?? '')),
                  const SizedBox(height: AppSpacing.md),
                ],
                // Only when the van is at the door: the code proves the goods arrived,
                // so showing it at booking taught the customer to read it out before
                // anything was delivered.
                // The code is only useful while the driver is at the door and the
                // delivery has not been recorded. A delivered move is past that:
                // the code did its job, and the instruction under it («share this
                // with the driver when the goods arrive») would be telling the
                // customer to hand over a code for a move that is already done.
                if (job.otpCode != null && job.status == JobStatus.atDropoff) ...<Widget>[
                  _OtpCard(code: job.otpCode!),
                  const SizedBox(height: AppSpacing.md),
                ],
                // A cancelled or expired move has no stages ahead of it, so the
                // four dots were a picture of a trip that will not happen. The
                // cancellation card below carries what replaced them: why, when,
                // and what it cost.
                if (job.status != JobStatus.cancelled && job.status != JobStatus.expired)
                  SectionCard(
                    title: l10n.statusTimeline,
                    // Four stages, with the exact state under them: the customer does not
                    // need at_pickup and loaded as separate steps, the driver does.
                    child: JobStageTracker(
                      status: job.status,
                      arabic: l10n.isArabic,
                      // A disputed move is a side state. It left the ladder at
                      // the stage it had reached, and the tracker has to show
                      // that far: a delivered-then-disputed move used to print
                      // four empty dots, as if it never left the request.
                      reachedStage: _furthestStage(job),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: l10n.summaryTitle,
                  // A job whose price has not been settled shows no amount at
                  // all rather than a confident zero: "0 ج.م" beside a live move
                  // reads as a free trip.
                  trailing: job.total > 0
                      ? Text(
                          MoneyFormat.egp(job.total, arabic: l10n.isArabic),
                          style: theme.textTheme.titleMedium,
                        )
                      : Text(l10n.pricePending,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.inkMuted)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      DetailRow(
                        label: l10n.pickupLabelShort,
                        // The street the card above shows, not the zone name: the
                        // receiver is meeting a van at an address.
                        value: job.pickupAddress?.trim().isNotEmpty == true
                            ? isolateValue(job.pickupAddress!)
                            : job.pickupLabel(l10n.isArabic, l10n.pickupLabelShort),
                      ),
                      DetailRow(
                        label: l10n.dropoffLabelShort,
                        value: job.dropoffAddress?.trim().isNotEmpty == true
                            ? isolateValue(job.dropoffAddress!)
                            : job.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort),
                      ),
                      DetailRow(
                        label: l10n.stepWhen,
                        value: job.scheduledAt == null
                            ? l10n.whenNow
                            : CairoDate.dateTime(job.scheduledAt!, arabic: l10n.isArabic),
                      ),
                      DetailRow(
                        label: l10n.paymentMethod,
                        value: job.isCashOnDelivery ? l10n.payCash : l10n.payOnline,
                      ),
                      if (job.receiverName != null)
                        DetailRow(label: l10n.receiverName, value: job.receiverName!),
                      if (!detailsComplete)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.error_outline_rounded,
                                  size: AppSpacing.iconSm, color: AppColors.danger),
                              const SizedBox(width: AppSpacing.xxs),
                              Expanded(
                                child: Text(
                                  l10n.detailsUnavailable,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.danger),
                                ),
                              ),
                              TextButton(onPressed: refreshAll, child: Text(l10n.retry)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                // A dropped connection must not turn the last confirmed price into
                // a silent one: the amount above stands, and this says how old it is.
                if (stale == null && lastSync != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Row(children: <Widget>[
                    const Icon(Icons.cloud_done_rounded,
                        size: AppSpacing.iconSm, color: AppColors.inkMuted),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        l10n.lastSyncAt(
                            CairoDate.relative(lastSync, arabic: l10n.isArabic)),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      ),
                    ),
                  ]),
                ],
                if (stale != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: <Widget>[
                      const Icon(Icons.cloud_off_rounded,
                          size: AppSpacing.iconSm, color: AppColors.warning),
                      const SizedBox(width: AppSpacing.xxs),
                      Expanded(
                        child: Text(
                          l10n.staleSummary(
                              CairoDate.relative(stale, arabic: l10n.isArabic)),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.warning),
                        ),
                      ),
                      // The map's own retry is the refresh on this screen; a
                      // second one beside the same sentence asked the same
                      // question twice.
                    ],
                  ),
                ],
                // The evidence, on the receipt itself: photos and the moment
                // they were taken. A customer who has just been handed their
                // goods should not have to open another screen to see what was
                // recorded at the door.
                if (job.proof != null &&
                    (job.status == JobStatus.completed || job.status == JobStatus.delivered)) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  SectionCard(
                    title: l10n.proofPhotos,
                    // The capture time, through the one formatter. Every date and
                    // time in the app goes through CairoDate, so this and the
                    // header above cannot disagree: they are the same function.
                    trailing: Text(
                      CairoDate.dateTime(job.proof!.capturedAt, arabic: l10n.isArabic),
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (job.proof!.photosWaived)
                          Text(l10n.proofPhotosWaived, style: theme.textTheme.bodyMedium)
                        else if (job.proof!.photoUrls.isEmpty)
                          Text(l10n.proofUnavailable, style: theme.textTheme.bodyMedium)
                        else
                          SizedBox(
                            height: AppSpacing.photo,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: <Widget>[
                                for (final String url in job.proof!.photoUrls)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                        end: AppSpacing.xs),
                                    child: ClipRRect(
                                      borderRadius:
                                          BorderRadius.circular(AppSpacing.radiusSm),
                                      child: Image.network(
                                        url,
                                        width: AppSpacing.photo,
                                        height: AppSpacing.photo,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: AppSpacing.photo,
                                          height: AppSpacing.photo,
                                          color: AppColors.divider,
                                          child: const Icon(Icons.broken_image_outlined,
                                              color: AppColors.inkMuted),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        if (job.proof!.signatureUrl != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: <Widget>[
                              const Icon(Icons.draw_rounded,
                                  size: AppSpacing.iconSm, color: AppColors.inkMuted),
                              const SizedBox(width: AppSpacing.xxs),
                              Text(l10n.proofSignatureOnFile,
                                  style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (job.status == JobStatus.delivered ||
                    job.status == JobStatus.completed) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryActionButton(
                    // The same button opens the proof and the rating screen. When
                    // there is a proof to read, say so: «قيّم السائق» hid the one
                    // place a shipper can see what happened to a delivered job.
                    // A delivered move is waiting on the customer and nothing else:
                    // the driver has recorded it, the money is settled, and the one
                    // thing that ends the journey is his confirmation. So that is what
                    // the button says. Once he has confirmed, the move is complete and
                    // the same button becomes the receipt.
                    label: job.status == JobStatus.delivered
                        ? l10n.confirmReceiptPrimary
                        : job.proof != null
                            ? l10n.reviewProof
                            : job.rating == null
                                ? l10n.rateDriver
                                : l10n.deliveryConfirmHeader,
                    // A receipt, not a star: this opens the proof. The star
                    // promised a rating the customer was not being asked for.
                    icon: job.status == JobStatus.delivered
                        ? Icons.task_alt_rounded
                        : job.proof != null
                            ? Icons.receipt_long_rounded
                            : Icons.star_rounded,
                    height: AppSpacing.driverTouch,
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => DeliveryConfirmationScreen(jobId: job.id),
                      ),
                    ),
                  ),
                ],
                // A cancelled move is the worst moment in the product, and the
                // screen has to answer three questions in order: what happened
                // and when, what it cost, and how to move on. The price, the fee
                // and the money that moved are separate rows, because one number
                // called "total" would hide which of them the customer still owes.
                if (job.status == JobStatus.cancelled) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  SectionCard(
                    title: l10n.cancelCardTitle(job.cancelledAt == null
                        ? CairoDate.dateTime(job.lastActivityAt, arabic: l10n.isArabic)
                        : CairoDate.dateTime(job.cancelledAt!, arabic: l10n.isArabic)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if ((job.cancelReason ?? '').trim().isNotEmpty) ...<Widget>[
                          Text(l10n.shipperCancelledReasonLabel,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.inkMuted)),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(job.cancelReason!.trim(),
                              style: theme.textTheme.bodyMedium,
                              textDirection: TextDirection.rtl),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        // The price is in the summary card above; repeating it here
                        // made this a second receipt. The cancellation card carries
                        // only what the cancellation itself cost.
                        // The fee exists only when there was a trip to pay for:
                        // a cancel before the van was loaded costs nothing, and
                        // showing the driver's share as a "fee" would invent a
                        // charge the customer never owed.
                        // What the cancellation cost, from the server's own
                        // terms: before the van arrived nothing is owed, at the
                        // door it is the trip fee, and after loading it is the
                        // whole move. The screen used to derive it from the
                        // driver's share, so a trip fee printed as zero and an
                        // after-loading cancellation printed nothing at all.
                        DetailRow(
                          label: l10n.cancelFeeLabel,
                          value: MoneyFormat.egp(_cancelCharge(job),
                              arabic: l10n.isArabic),
                        ),
                        if (job.paymentMethod == 'online')
                          DetailRow(
                            label: l10n.cancelRefundLabel,
                            value: MoneyFormat.egp(
                                (job.total - _cancelCharge(job)).clamp(0, job.total),
                                arabic: l10n.isArabic),
                          )
                        else if (_cancelCharge(job) == 0)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xxs),
                            child: Text(l10n.cancelNothingPaid,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.inkMuted)),
                          )
                        else
                          // Cash, and something is owed: the fee above is what
                          // the cancellation costs, not what has been handed
                          // over. Without this row the two read as the same.
                          DetailRow(
                            label: l10n.cancelPaidLabel,
                            value: MoneyFormat.egp(0, arabic: l10n.isArabic),
                          ),
                        // The goods were on the van: they go back to the pickup
                        // and the customer is told so, with whether it has
                        // happened yet. The block did not exist, so the worst
                        // state in the product - cancelled with the customer's
                        // furniture in a stranger's van - said nothing about it.
                        if (job.cancellation?.returnRequired ?? false) ...<Widget>[
                          DetailRow(
                            label: l10n.cancelReturnLabel,
                            value: job.cancellation!.returnedAt == null
                                ? l10n.cancelReturnOpen
                                : l10n.cancelReturnDone,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryActionButton(
                    label: l10n.rebookAction,
                    icon: Icons.refresh_rounded,
                    height: AppSpacing.driverTouch,
                    onPressed: () => _rebook(job),
                  ),
                ],
                // A search that found nobody ends with two ways forward rather
                // than a dead end: look again on the same route, or pick the
                // time first. Both are a new booking, and both say where they
                // came from so the old move is visibly their parent.
                if (job.status == JobStatus.expired) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryActionButton(
                    label: l10n.searchAgainAction,
                    icon: Icons.search_rounded,
                    height: AppSpacing.driverTouch,
                    onPressed: () => _rebook(job, step: 0),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  PrimaryActionButton(
                    label: l10n.pickTime,
                    icon: Icons.schedule_rounded,
                    tone: ActionTone.outline,
                    height: AppSpacing.driverTouch,
                    onPressed: () => _rebook(job, step: 2),
                  ),
                ],
                if (job.status.isCancellableByShipper) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryActionButton(
                    label: l10n.cancelJob,
                    tone: ActionTone.danger,
                    height: AppSpacing.statusBadge,
                    onPressed: () => _cancel(job),
                  ),
                ],
          ];

          // Phone: one scrolling column, as before. Wide: the map and the
          // status banner take the window, and the driver, the door code, the
          // timeline, the facts and the way out sit in a fixed column beside
          // them, so the shipper can read state and map together.
          if (!wide) {
            return RefreshIndicator(
              color: AppColors.deepGreen,
              onRefresh: () async {
                await ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
                ref.invalidate(jobTrackProvider(widget.jobId));
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.md,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                children: blocks.where((Widget w) => w is! _PaneSplit).toList(),
              ),
            );
          }
          final int split = blocks.indexWhere((Widget w) => w is _PaneSplit);
          final List<Widget> mainPane =
              split < 0 ? blocks : blocks.sublist(0, split);
          final List<Widget> sidePane = split < 0
              ? const <Widget>[]
              : blocks.sublist(split + 1).where((Widget w) => w is! _PaneSplit).toList();
          // On the page grid: the map is big, but it is placed on the same
          // 1240 column as every other screen, not run to the window edges.
          return WidePage(
            padding: EdgeInsets.zero,
            child: TwoPanePage(
            list: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, 0, AppSpacing.xxl),
              children: sidePane,
            ),
            detail: ListView(
              padding: const EdgeInsets.fromLTRB(0, AppSpacing.md, AppSpacing.screen, AppSpacing.xxl),
              children: mainPane,
            ),
            ),
          );
        },
      ),
    );
  }
}

/// Marks where the wide layout splits into its two panes. It renders nothing.
class _PaneSplit extends StatelessWidget {
  const _PaneSplit();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    // The fill, the icon and the words all belong to one state, so they move
    // together: the block cross-fades its colour and swaps the label with a short
    // fade-and-rise when the move advances. Nothing spins, nothing bounces - the
    // change is the only thing that moves (audit pages 4-6). Reduced motion turns
    // all of it off.
    final Duration change =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change;
    return AnimatedContainer(
      duration: change,
      curve: AppMotion.curve,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: jobStatusFill(job.status),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        children: <Widget>[
          AnimatedSwitcher(
            duration: change,
            switchInCurve: AppMotion.curve,
            switchOutCurve: AppMotion.curve,
            child: Icon(jobStatusIcon(job.status),
                key: ValueKey<JobStatus>(job.status),
                size: AppSpacing.iconStatus,
                color: jobStatusColor(job.status)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AnimatedSwitcher(
                  duration: change,
                  switchInCurve: AppMotion.curve,
                  switchOutCurve: AppMotion.curve,
                  transitionBuilder: (Widget child, Animation<double> animation) =>
                      FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.18),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: <Widget>[
                      ...previous,
                      if (current != null) current,
                    ],
                  ),
                  child: Text(
                    jobStatusLabel(l10n, job.status),
                    key: ValueKey<JobStatus>(job.status),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: jobStatusColor(job.status),
                    ),
                  ),
                ),
                Text(
                  // A closed move has no heartbeat to report: the last thing
                  // that happened is when it stopped, and that is a time, not
                  // "9 minutes ago" that keeps counting on a dead trip.
                  // A search that has not found anyone yet has one honest time:
                  // when the customer asked. «آخر تحديث» beside «بندوّر على سواق
                  // قريب» reads as how long the search has been running, which is
                  // a different fact and not one this screen knows.
                  // The driver recorded the delivery and the customer has not
                  // confirmed: the line under the banner says what is left to
                  // do instead of how long ago somebody else acted.
                  job.status == JobStatus.delivered
                      ? l10n.statusDriverRecordedBody
                      : job.status == JobStatus.requested
                      ? l10n.requestedAt(
                          CairoDate.relative(job.createdAt, arabic: l10n.isArabic))
                      : job.status == JobStatus.cancelled
                      ? l10n.trackCancelledAt(
                          CairoDate.dateTime(job.lastActivityAt, arabic: l10n.isArabic))
                      : job.status == JobStatus.expired
                          ? l10n.trackExpiredAt(
                              CairoDate.dateTime(job.lastActivityAt, arabic: l10n.isArabic))
                      // A finished move is a receipt, and a receipt carries the
                      // date it happened, not how long ago it was.
                      : job.status == JobStatus.completed || job.status == JobStatus.delivered
                          ? l10n.trackCompletedAt(
                              CairoDate.dateTime(job.lastActivityAt, arabic: l10n.isArabic))
                          : l10n.trackLastUpdate(
                              CairoDate.relative(job.lastActivityAt, arabic: l10n.isArabic),
                            ),
                  style: theme.textTheme.bodySmall,
                ),
                // The state is said once, here. The request line only adds what
                // the customer is waiting for, not a second copy of the status.
                if (job.status == JobStatus.requested)
                  Text(l10n.awaitingDriverBody, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.job, required this.onCall});

  final Job job;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      title: l10n.driverLabel,
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: AppSpacing.lg,
            backgroundColor: AppColors.greenTint,
            child: Text(
              job.driverName == null || job.driverName!.trim().isEmpty
                  ? '؟'
                  : job.driverName!.trim().substring(0, 1),
              style: theme.textTheme.titleMedium?.copyWith(color: AppColors.deepGreen),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  job.driverName == null ? l10n.driverLabel : job.driverName!,
                  style: theme.textTheme.titleSmall,
                ),
                // A driver with no ratings yet is not a driver with a rating of
                // dash: the star and the dash together read as a broken number
                // (Hassan, section 7).
                if (job.driverRating == null)
                  Text(l10n.driverNew,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkMuted))
                else
                  Row(
                    children: <Widget>[
                      const Icon(Icons.star_rounded,
                          size: AppSpacing.iconTiny, color: AppColors.starFill),
                      const SizedBox(width: AppSpacing.micro),
                      Text(
                        MoneyFormat.number(job.driverRating!, decimals: 1),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          IconButton.filled(
            onPressed: onCall,
            style: IconButton.styleFrom(backgroundColor: AppColors.deepGreen),
            icon: const Icon(Icons.call_rounded, color: AppColors.onDark),
            tooltip: l10n.callDriver,
          ),
        ],
      ),
    );
  }
}

class _OtpCard extends StatelessWidget {
  const _OtpCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.lock_outline_rounded,
                  color: AppColors.onDarkMuted, size: AppSpacing.iconMd),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.jobOtpTitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: AppColors.onDark),
                ),
              ),
              IconButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code));
                },
                icon: const Icon(Icons.copy_rounded,
                    size: AppSpacing.iconSm, color: AppColors.onDarkMuted),
                tooltip: l10n.save,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            code.split('').join(' '),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.displaySmall?.copyWith(
              color: AppColors.onDark,
              letterSpacing: AppSpacing.progress,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.jobOtpBody,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
          ),
          Text(
            l10n.otpShareHint,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
          ),
          // The review asked for a way through when the code cannot be produced. Support
          // can always read it out (ops sees it at any status), so the card says so
          // rather than leaving the customer stuck at the door.
          Text(
            l10n.otpFallback,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
          ),
        ],
      ),
    );
  }
}

/// The cancel dialog: what it costs, why, and a confirm that only lights up
/// once the reason is written.
class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.job, required this.l10n});

  final Job job;
  final AppLocalizations l10n;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final TextEditingController _reason = TextEditingController();

  static const int _minReason = 3;

  bool get _canConfirm => _reason.text.trim().length >= _minReason;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    final Job job = widget.job;
    return AlertDialog(
      title: Text(l10n.cancelJobTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Page 10's fee. Before the load is on the van there is nothing to
          // charge and the dialog says so. After that the driver has already
          // driven, and the fee is his full share of the trip - the job's own
          // payout, the same number the ledger writes - so the dialog names it
          // as a real amount instead of warning in the abstract.
          Text(
            job.status.cancelCarriesDriverFee || job.status == JobStatus.atPickup
                ? l10n.cancelFeeBody(
                    MoneyFormat.egp(job.status == JobStatus.atPickup ? (job.total * 0.1).round() : job.total, arabic: l10n.isArabic))
                : l10n.cancelJobBody,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _reason,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.cancelReasonLabel,
              helperText: _canConfirm ? null : l10n.cancelReasonRequired,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          // The page's wording: the way out of a cancel is to carry on.
          child: Text(l10n.keepMove),
        ),
        // The one action in the app that cannot be undone wears the filled
        // destructive button, the way the rest of the app marks that class of
        // action, and it stays dark until there is a reason to act on.
        FilledButton(
          onPressed: _canConfirm ? () => Navigator.of(context).pop(_reason.text.trim()) : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.danger,
            foregroundColor: AppColors.onDark,
            disabledBackgroundColor: AppColors.danger.withValues(alpha: 0.3),
          ),
          child: Text(l10n.cancelConfirm),
        ),
      ],
    );
  }
}

/// What cancelling this move costs, from the server's terms. A payload that
/// predates the terms keeps the old reading: the trip total once the van was
/// loaded, nothing before it.
int _cancelCharge(Job job) {
  final JobCancellation? terms = job.cancellation;
  if (terms != null) return terms.charge;
  return job.pickedUpAt != null ? job.total : 0;
}

/// The furthest stage a move reached, read from its own events. Side states
/// (cancelled, expired, disputed) are skipped: they say what happened, not how
/// far the move got.
JobStage? _furthestStage(Job job) {
  JobStage? furthest;
  for (final JobEvent event in job.events) {
    if (isSideState(event.status)) continue;
    final JobStage stage = stageOfStatus(event.status);
    if (furthest == null || stage.index > furthest.index) furthest = stage;
  }
  return furthest;
}
