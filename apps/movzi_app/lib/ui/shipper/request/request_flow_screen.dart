import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/local/address_book.dart';
import '../../../data/models/job.dart';
import '../../../data/state/jobs_controller.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../core/config/env.dart';
import '../../../data/models/zone.dart';
import '../../../data/state/zones_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/wide_page.dart';
import '../../shared/desktop_patterns.dart';
import '../../shared/section_card.dart';
import '../../shared/money_text.dart';
import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/money_format.dart';
import '../../../core/config/vehicle_classes.dart';
import '../../shared/async_state_view.dart';
import '../tracking_screen.dart';
import 'step_confirm.dart';
import 'step_price.dart';
import 'step_what.dart';
import 'step_where.dart';
import 'step_when.dart';
import '../../shared/responsive_sheet.dart';

/// The four-step request flow: what, from where, to where, when, then the
/// price and the booking in one place. The customer answers in that order because that is the order they
/// think in; the vehicle is chosen by the estimator, never asked for.
class RequestFlowScreen extends ConsumerStatefulWidget {
  const RequestFlowScreen({this.fromRebook = false, super.key});

  /// True when the screen was opened on a draft that was filled from a previous
  /// move. The fresh-start reset would throw that draft away, which is the whole
  /// point of a re-book.
  final bool fromRebook;

  @override
  ConsumerState<RequestFlowScreen> createState() => _RequestFlowScreenState();
}

class _RequestFlowScreenState extends ConsumerState<RequestFlowScreen> {
  Timer? _expiry;

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Dev builds can open the flow on a chosen step with a filled draft, so
      // the steps can be photographed without typing into the form.
      final String? seed = Env.isDev ? Uri.base.queryParameters['step'] : null;
      if (seed != null) {
        final int step = int.tryParse(seed) ?? 0;
        ref.read(zonesProvider.future).then((List<Zone> zones) {
          ref.read(requestFlowProvider.notifier).seedForScreenshots(step, zones);
        });
        return;
      }
      // Opening the flow again keeps what the customer already typed: a dropped
      // connection, a phone call, or a look at the price and back must not wipe the
      // address and the load (audit page 6). A finished booking clears the draft itself,
      // and starting over is an explicit action on the screen.
      if (!widget.fromRebook &&
          ref.read(requestFlowProvider).items.isEmpty &&
          ref.read(requestFlowProvider).pickupAddress.isEmpty) {
        ref.read(requestFlowProvider.notifier).reset();
      }
    });
  }

  String _title(AppLocalizations l10n, int step) {
    switch (step) {
      case 0:
        return l10n.stepWhat;
      case 1:
        return l10n.stepWhere;
      case 2:
        return l10n.stepWhen;
      case 3:
        return l10n.stepPrice;
      default:
        return l10n.stepPrice;
    }
  }

  bool _canAdvance(RequestDraft draft) {
    switch (draft.step) {
      case 0:
        return draft.hasItems;
      case 1:
        return draft.hasZones && draft.hasAddresses;
      case 2:
        return draft.hasSchedule;
      case 3:
        return !draft.quoteBusy;
      default:
        return draft.quote != null && !draft.quoteBusy;
    }
  }

  /// Set when the customer left the review to edit one section, so saving that
  /// section comes back to the review instead of making them press it again.
  bool _returnToReview = false;

  /// The tap that closes the review must not also reach the button underneath it.
  /// Without this the sheet popped and the same finger re-opened it one frame
  /// later, which read as the edit link doing nothing.
  bool _ignoreReviewTap = false;

  Future<void> _advance(RequestDraft draft) async {
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    if (draft.step < RequestDraft.stepCount - 1) {
      controller.next();
      if (_returnToReview && draft.step + 1 == RequestDraft.stepCount - 1) {
        _returnToReview = false;
        await _openBookingSheet();
      }
      return;
    }
    if (draft.quote == null || draft.quote!.isExpired) {
      await controller.requestQuote();
      return;
    }
    if (draft.effectiveVehicleCode != draft.quote!.vehicle.code) {
      controller.selectVehicle(draft.quote!.vehicle.code);
      return;
    }
    // The last step does not advance to a page: it opens the booking sheet, which carries
    // the receiver, the payment method and the one button that spends the money.
    await _openBookingSheet();
  }

  Future<void> _openBookingSheet() async {
    if (_ignoreReviewTap) {
      return;
    }
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final Job? job = await showSheet<Job>(
      context,
      isScrollControlled: true,
      backgroundColor: AppColors.offWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
      ),
      builder: (BuildContext sheetContext) => _BookingSheet(
        onEdit: (int step) {
          _ignoreReviewTap = true;
          _returnToReview = true;
          controller.goToStep(step);
          // Close the review by removing its own route rather than by popping the
          // navigator: popping from inside a sheet that is also driving a state
          // change left the sheet on screen with the step underneath already
          // changed, which read as the edit link doing nothing.
          final ModalRoute<Object?>? sheetRoute = ModalRoute.of(sheetContext);
          if (sheetRoute != null) {
            Navigator.of(sheetContext).removeRoute(sheetRoute);
          }
          // Long enough to cover the closing animation and the pointer-up that
          // follows it, short enough that the button is live again by the time
          // the customer is back on the review.
          Future<void>.delayed(const Duration(milliseconds: 400), () {
            if (mounted) {
              _ignoreReviewTap = false;
            }
          });
        },
        onBook: () async {
          if (ref.read(requestFlowProvider).quote?.isExpired == true) {
            Navigator.of(sheetContext).pop();
            if (mounted) setState(() {});
            return;
          }
          final Job? booked = await controller.book();
          if (booked != null && sheetContext.mounted) {
            Navigator.of(sheetContext).pop(booked);
          }
        },
      ),
    );
    if (!mounted || job == null) {
      return;
    }
    await _offerToKeepAddresses(job);
    if (!mounted) {
      return;
    }
    controller.reset();
    ref.read(shipperJobsProvider.notifier).refresh();
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => TrackingScreen(jobId: job.id),
      ),
    );
  }

  /// The one question the audit asks for on page 6: saving an address needs a
  /// yes. It comes after the move is placed, never before, so nothing interrupts
  /// a booking that has not happened yet - and a customer who says "not now" has
  /// nothing written to the address book.
  String _zoneName(String zoneId) {
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    for (final Zone z in zones) {
      if (z.id == zoneId) {
        return z.nameAr ?? z.name;
      }
    }
    return '';
  }

  Future<void> _offerToKeepAddresses(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AddressBook book = AddressBook();
    final List<SavedAddress> existing = await book.list();
    final List<SavedAddress> candidates = <SavedAddress>[
      if ((job.pickupAddress ?? '').trim().isNotEmpty && job.pickupZoneId != null)
        SavedAddress(
          text: job.pickupAddress!.trim(),
          zoneId: job.pickupZoneId!,
          zoneName: _zoneName(job.pickupZoneId!),
        ),
      if ((job.dropoffAddress ?? '').trim().isNotEmpty && job.dropoffZoneId != null)
        SavedAddress(
          text: job.dropoffAddress!.trim(),
          zoneId: job.dropoffZoneId!,
          zoneName: _zoneName(job.dropoffZoneId!),
        ),
    ].where((SavedAddress a) => !existing.any((SavedAddress e) => e.samePlace(a))).toList();
    if (candidates.isEmpty || !mounted) {
      return;
    }
    final bool? keep = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.addressSaveTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.addressSaveBody),
            const SizedBox(height: AppSpacing.sm),
            for (final SavedAddress a in candidates)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Text('• ${a.text} — ${a.zoneName}'),
              ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.addressSaveNo),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.addressSaveYes),
          ),
        ],
      ),
    );
    if (keep != true) {
      return;
    }
    for (final SavedAddress a in candidates) {
      await book.save(a);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    ref.listen(requestFlowProvider.select((draft) => draft.quote?.expiresAt), (_, expiry) {
      _expiry?.cancel();
      if (expiry == null || !expiry.isAfter(DateTime.now())) return;
      _expiry = Timer(expiry.difference(DateTime.now()) + AppContent.expiryMargin, () {
        if (mounted) setState(() {});
      });
    });
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: l10n.back,
          onPressed: () {
            if (draft.step == 0) {
              Navigator.of(context).pop();
            } else {
              controller.back();
            }
          },
        ),
        title: Text(_title(l10n, draft.step)),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
              AppSpacing.lg + MediaQuery.textScalerOf(context).scale(AppSpacing.iconMd)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.none,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: WidePage(
              padding: EdgeInsets.zero,
              child: WideColumn(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Only the counter here: the step's name is already the app bar title, and
                // repeating it in this row printed the same words twice on one screen.
                // It is a live region so a screen reader hears the step change once,
                // instead of the counter being re-read every time anything repaints.
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.stepOf('${draft.step + 1}', '${RequestDraft.stepCount}'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                // A photo that did not upload is said out loud, on the step that carries
                // the price: the customer decides to retry it or to continue without it,
                // instead of finding out at the door that the driver has no picture of
                // what is coming (audit page 6).
                if (draft.photosFailed > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.photosUploadFailed(
                            '${draft.photosUploaded}', '${draft.photosRequested}'),
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                      ),
                    ),
                  ),
                if ((draft.rebookedFromRef ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      l10n.rebookedFrom(draft.rebookedFromRef!),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                const SizedBox(height: AppSpacing.progress),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.xxs),
                  child: LinearProgressIndicator(
                    value: (draft.step + 1) / RequestDraft.stepCount,
                    minHeight: AppSpacing.progressThin,
                    backgroundColor: AppColors.divider,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deepGreen),
                  ),
                ),
              ],
                ),
              ),
            ),
          ),
        ),
      ),
      // The steps are a form: one column of inputs on the grid's leading edge,
      // the action in a fixed bar under it, and at wide an aside that states the
      // answers so far while the column scrolls.
      body: FormPage(
        body: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change,
          switchInCurve: AppMotion.curve,
          child: switch (draft.step) {
            0 => const StepWhat(),
            1 => const StepWhere(),
            2 => const StepWhen(),
            _ => const StepPrice(),
          },
        ),
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PrimaryActionButton(
              label: draft.step == RequestDraft.stepCount - 1
                  ? (
                      // A failed attempt is a retry, not a first calculation:
                      // the button that failed comes back saying what it now is.
                      draft.quoteError != null
                      ? l10n.retry
                      : draft.quote == null
                      ? l10n.getPrice
                      : draft.quote!.isExpired
                          ? l10n.refreshQuote
                          : draft.effectiveVehicleCode != draft.quote!.vehicle.code
                              ? l10n.backToQuote
                              : l10n.reviewMove)
                  : l10n.continueLabel,
              icon: draft.step == RequestDraft.stepCount - 1
                  ? Icons.receipt_long_rounded
                  : Icons.arrow_forward_rounded,
              busy: draft.quoteBusy || draft.bookingBusy,
              height: AppSpacing.driverTouch,
              onPressed: _canAdvance(draft) ? () => _advance(draft) : null,
            ),
          ],
        ),
        aside: _RequestAside(draft: draft),
      ),
    );
  }
}

/// The aside on the wide request flow: the answers so far, stated. It is not a
/// second set of inputs - every field in it is edited in the column - and it
/// does not scroll with the column.
class _RequestAside extends StatelessWidget {
  const _RequestAside({required this.draft});

  final RequestDraft draft;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final VehicleClassInfo? vehicle = VehicleCatalog.byCode(draft.effectiveVehicleCode);
    String? or(String value, String? zoneName) {
      if (value.trim().isNotEmpty) return value.trim();
      return (zoneName == null || zoneName.trim().isEmpty) ? null : zoneName;
    }

    final String? pickup = or(draft.pickupAddress, draft.pickupZone?.displayName(l10n.isArabic));
    final String? dropoff = or(draft.dropoffAddress, draft.dropoffZone?.displayName(l10n.isArabic));
    final String? when = draft.scheduledNow
        ? l10n.whenNow
        : (draft.scheduledAt == null
            ? null
            : CairoDate.dateTime(draft.scheduledAt!, arabic: l10n.isArabic));
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.md),
      child: SectionCard(
        title: l10n.summaryTitle,
        trailing: draft.quote == null
            ? null
            : MoneyText(draft.quote!.total,
                arabic: l10n.isArabic, style: theme.textTheme.titleMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // A row appears when it has something to say. A summary of four
            // dashes reads as broken, not as empty.
            if (pickup != null)
              DetailRow(label: l10n.pickupLabelShort, value: pickup),
            if (dropoff != null)
              DetailRow(label: l10n.dropoffLabelShort, value: dropoff),
            if (when != null) DetailRow(label: l10n.stepWhen, value: when),
            if (vehicle != null)
              DetailRow(label: l10n.vehicleRequired, value: vehicle.name(arabic: l10n.isArabic)),
            if (draft.quote != null)
              DetailRow(
                  label: l10n.totalLabel,
                  value: MoneyFormat.egp(draft.quote!.total, arabic: l10n.isArabic),
                  emphasized: true),
            if (pickup == null && dropoff == null && when == null && draft.quote == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Text(l10n.summaryEmpty,
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The last look, as a sheet over the price: the route, the time, the vehicle, the total,
/// who receives it and how it is paid, with one button under it.
///
/// The quote can expire while the customer is reading it. The sheet used to close
/// itself in that case and send the customer back to a button that said "refresh",
/// which refreshed the price without ever asking whether they still agreed to it.
/// It now stays open, states that the price is out of date, fetches the new one and
/// asks for a second press - and says what the number was before.
class _BookingSheet extends ConsumerStatefulWidget {
  const _BookingSheet({required this.onBook, required this.onEdit});

  final Future<void> Function() onBook;

  /// Sent back to the flow's owner: close the sheet, go to that step, and come
  /// back to this review once it is saved.
  final void Function(int step) onEdit;

  @override
  ConsumerState<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends ConsumerState<_BookingSheet> {
  /// The total the customer was looking at when it expired, so the new one can be
  /// shown against it instead of replacing it silently.
  int? _wasTotal;

  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Expiry is a clock, not a state change: without a tick the sheet kept
    // offering "احجز النقلة" over a price that had already run out, and only
    // rebuilt when something else happened to move.
    _tick = Timer.periodic(AppContent.clockTick, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final bool expired = draft.quote?.isExpired ?? false;
    final int? now = draft.quote?.total;
    // A scheduled slot can go by while the customer is reading this sheet. It is
    // the same failure as an expired price: the number they are agreeing to is no
    // longer the one the app would send. The slot is offered again, one hour on,
    // and everything they typed is kept.
    final bool slotGone = !draft.scheduledNow &&
        draft.scheduledAt != null &&
        !draft.scheduledAt!.isAfter(DateTime.now());
    final DateTime nextSlot = _nextBookableSlot(CairoDate.toCairo(DateTime.now()));
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.86),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: StepConfirm(onEdit: widget.onEdit)),
              // The button bar is a surface of its own, with a border above it: without
              // one, the last card in the list met the button with nothing between them and
              // read as though the button were cutting the card off.
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.offWhite,
                  border: Border(top: BorderSide(color: AppColors.divider)),
                ),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.md,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (expired) ...<Widget>[
                    Text(
                      l10n.quoteExpiredNotice,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.danger),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ] else if (_wasTotal != null && now != null && now != _wasTotal) ...<Widget>[
                    Text(
                      l10n.quotePriceChanged('$now', '$_wasTotal'),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  if (slotGone)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              l10n.slotGoneNotice,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.danger),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              controller.setScheduledAt(nextSlot);
                              await controller.requestQuote();
                            },
                            child: Text(l10n.takeNearestSlot(
                                CairoDate.dateTime(nextSlot, arabic: l10n.isArabic))),
                          ),
                        ],
                      ),
                    ),
                  if (draft.bookingError != null)
                    Semantics(
                        liveRegion: true,
                        child: Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Text(errorMessage(context, draft.bookingError!),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: AppColors.danger)))),
                  PrimaryActionButton(
                    // The one button that spends money says the amount on it,
                    // and the amount is read from the live quote on every tick:
                    // a button that says only "book" makes the customer scroll
                    // back up to check what they are agreeing to.
                    label: expired
                        ? l10n.refreshQuote
                        : now == null
                            ? l10n.confirmBooking
                            : l10n.confirmBookingAmount(
                                MoneyFormat.egp(now, arabic: l10n.isArabic),
                              ),
                    icon: expired ? Icons.refresh_rounded : Icons.check_rounded,
                    busy: draft.bookingBusy || draft.quoteBusy,
                    height: AppSpacing.driverTouch,
                    // Expired: fetch the new price and stay on this sheet. Live: book.
                    onPressed: expired
                        ? () async {
                            setState(() => _wasTotal = now);
                            await controller.requestQuote();
                          }
                        : draft.hasReceiver && !draft.bookingBusy && !slotGone
                            ? widget.onBook
                            : null,
                  )
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The next hour the service can actually serve, in Cairo time: one hour on from
/// now if the working day has room, otherwise the default hour tomorrow.
DateTime _nextBookableSlot(DateTime nowCairo) {
  final int hour = nowCairo.hour + 1;
  if (hour <= 20) {
    return CairoDate.wallToInstant(nowCairo.year, nowCairo.month, nowCairo.day, hour);
  }
  final DateTime tomorrow = nowCairo.add(const Duration(days: 1));
  return CairoDate.wallToInstant(
      tomorrow.year, tomorrow.month, tomorrow.day, AppLimits.defaultHour);
}
