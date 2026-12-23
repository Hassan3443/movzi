import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/vehicle_classes.dart';
import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/money_format.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/quote.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';

import '../../shared/async_state_view.dart';
import '../../shared/price_breakdown_card.dart';
import '../../shared/section_card.dart';
import '../../shared/truck_load_bar.dart';
import '../../shared/vehicle_class_picker.dart';

/// Step 4: the estimator's answer.
///
/// The customer is shown one recommended class with the reason, the price
/// itemised, and the classes above it at their own totals. Nothing here asks
/// them to pick a vehicle first: the recommendation is the default, and
/// changing it is a deliberate act.
class StepPrice extends ConsumerStatefulWidget {
  const StepPrice({super.key});

  @override
  ConsumerState<StepPrice> createState() => _StepPriceState();
}

class _StepPriceState extends ConsumerState<StepPrice> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(AppContent.clockTick, (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final Quote? quote = draft.quote;

    if (quote == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        children: <Widget>[
          const SizedBox(height: AppSpacing.lg),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The failure lives where the price would have been, because that
                // is the space the customer is looking at. It used to sit in the
                // action bar as a red line under a top strip that said the same
                // thing, so the same failure was read twice and the page was
                // still empty in the middle.
                if (draft.quoteError != null) ...<Widget>[
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: AppSpacing.iconHero,
                    color: AppColors.warning,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.unreachable,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    errorMessage(context, draft.quoteError!),
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else ...<Widget>[
                const Icon(
                  Icons.calculate_rounded,
                  size: AppSpacing.iconHero,
                  color: AppColors.deepGreen,
                ),
                const SizedBox(height: AppSpacing.sm),
                // No step title here: the app bar already names this step, and printing it
                // again made the empty state repeat the header.
                Text(
                  l10n.priceSubtitle,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                ],
                if (draft.quoteBusy) const LinearProgressIndicator(),
              ],
            ),
          ),
        ],
      );
    }

    final VehicleClassInfo? chosen = VehicleCatalog.byCode(draft.effectiveVehicleCode);
    if (quote.overflow) {
      return SectionCard(
        title: l10n.bizNewOverflow,
        child: Text(l10n.isArabic
            ? 'ارجع للحمولة وراجع الكميات، أو قسّمها على أكتر من نقلة.'
            : 'Review the quantities or split this load across multiple bookings.'),
      );
    }
    final bool expired = quote.isExpired;
    final int selectedTotal = draft.total;
    final bool comparing = draft.effectiveVehicleCode != quote.vehicle.code;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.deepGreen,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(comparing ? l10n.comparisonPrice : l10n.totalLabel,
                  style: theme.textTheme.labelMedium?.copyWith(color: AppColors.onDarkMuted)),
              Text(MoneyFormat.egp(selectedTotal, arabic: l10n.isArabic),
                  style: theme.textTheme.displaySmall?.copyWith(color: AppColors.onDark)),
              const SizedBox(height: AppSpacing.sm),
              const Divider(color: AppColors.greenMid),
              const SizedBox(height: AppSpacing.sm),
              Text(
                  draft.effectiveVehicleCode == quote.vehicle.code
                      ? l10n.recommendedVehicle
                      : l10n.selectedVehicle,
                  style: theme.textTheme.labelMedium?.copyWith(color: AppColors.onDarkMuted)),
              Text(chosen?.name(arabic: l10n.isArabic) ?? l10n.recommendedVehicle,
                  style: theme.textTheme.titleLarge?.copyWith(color: AppColors.onDark)),
              if (chosen != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.vehicleCapacity(
                    MoneyFormat.number(chosen.payloadKg),
                    MoneyFormat.number(chosen.volumeM3),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
                ),
              ],
              const SizedBox(height: AppSpacing.xxs),
              // What the amount covers, in the same breath as the amount. Only
              // said when it is true: the loading hand is in this total because
              // the customer asked for it, not as a claim about every quote.
              Text(
                draft.needsLoadingHelp
                    ? '${l10n.distanceLabel} ${MoneyFormat.distanceKm(quote.distanceKm, arabic: l10n.isArabic)} · ${l10n.includesLoading}'
                    : '${l10n.distanceLabel} ${MoneyFormat.distanceKm(quote.distanceKm, arabic: l10n.isArabic)}',
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.onDarkMuted),
              ),
              const SizedBox(height: AppSpacing.sm),
              // The countdown belongs to the number it governs, not to a row of
              // its own under the card: a price with a timer somewhere else is
              // read as two unrelated facts.
              Row(
                children: <Widget>[
                  Icon(
                    expired ? Icons.timer_off_rounded : Icons.timer_outlined,
                    size: AppSpacing.iconSm,
                    color: expired ? AppColors.onDark : AppColors.onDarkMuted,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      expired
                          ? l10n.quoteExpired
                          : l10n.quoteExpiresIn(
                              CairoDate.countdown(quote.expiresAt, arabic: l10n.isArabic),
                            ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: expired ? AppColors.onDark : AppColors.onDarkMuted,
                        fontWeight: expired ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (comparing) Text(l10n.comparisonOnly, style: theme.textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.sm),
        if (quote.volumeM3 > 0 || quote.weightKg > 0) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          TruckLoadBar(
            volumePct: chosen != null && chosen.volumeM3 > 0
                ? (quote.volumeM3 / chosen.volumeM3) * 100
                : 0,
            weightPct: chosen != null && chosen.payloadKg > 0
                ? (quote.weightKg / chosen.payloadKg) * 100
                : 0,
            volumeM3: quote.volumeM3,
            volumeCapacityM3: chosen?.volumeM3 ?? 0,
            weightKg: quote.weightKg,
            payloadKg: chosen?.payloadKg.toDouble() ?? 0,
            over: chosen != null && (quote.volumeM3 > chosen.volumeM3 || quote.weightKg > chosen.payloadKg),
            arabic: l10n.isArabic,
            caption: l10n.loadLabel,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.sizeDecidesClass,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          // Close to the ceiling, the class is a guess made from a category and a
          // count. Asking for one measurement here is cheap; discovering at the
          // door that the sofa does not fit is not.
          if (chosen != null &&
              ((chosen.volumeM3 > 0 &&
                      quote.volumeM3 >= chosen.volumeM3 * (1 - AppContent.classCeilingMargin)) ||
                  (chosen.payloadKg > 0 &&
                      quote.weightKg >=
                          chosen.payloadKg * (1 - AppContent.classCeilingMargin)))) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            SectionCard(
              title: l10n.nearCeilingTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.nearCeilingBody, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: AppSpacing.xs),
                  OutlinedButton.icon(
                    onPressed: () => controller.goToStep(0),
                    icon: const Icon(Icons.straighten_rounded, size: AppSpacing.iconMd),
                    label: Text(l10n.nearCeilingAction),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.md),
        if (!comparing)
          SectionCard(
            title: l10n.whyThisVehicle,
            trailing: IconButton(
              onPressed: draft.quoteBusy ? null : () => controller.requestQuote(),
              icon: const Icon(Icons.refresh_rounded, size: AppSpacing.iconMd),
              tooltip: l10n.refreshQuote,
            ),
            // Built here from the numbers, not printed from the server's English reason:
            // the quote carries the volume, the weight and the class, so the sentence can be
            // in the reader's language and in the app's voice.
            child: Text(
              chosen == null
                  ? l10n.recommendedVehicle
                  // The generated signature is alphabetical (capacity, payload, vehicle,
                  // volume, weight), not the order the placeholders appear in the sentence.
                  : l10n.whyThisVehicleBody(
                      _volume(chosen.volumeM3),
                      MoneyFormat.number(chosen.payloadKg),
                      chosen.name(arabic: l10n.isArabic),
                      _volume(quote.volumeM3),
                      MoneyFormat.number(quote.weightKg),
                    ),
              style: theme.textTheme.bodyMedium,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.compareVehicles,
          child: VehicleClassPicker(
            quote: quote,
            selectedCode: draft.effectiveVehicleCode,
            arabic: l10n.isArabic,
            onSelected: controller.selectVehicle,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!comparing)
          SectionCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(l10n.priceBreakdownTitle, style: theme.textTheme.titleMedium),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.none,
                AppSpacing.md,
                AppSpacing.md,
              ),
              children: <Widget>[
                PriceBreakdownCard(
                  quote: quote,
                  arabic: l10n.isArabic,
                  totalOverride: quote.total,
                ),
              ],
            ),
          ),
        if (quote.returnLeg.available) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.returnLegAvailable,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.returnLegNote,
                  style: theme.textTheme.bodyMedium,
                ),
                if (quote.returnLeg.priceFrom != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  DetailRow(
                    label: l10n.returnLeg,
                    value: MoneyFormat.egp(quote.returnLeg.priceFrom!, arabic: l10n.isArabic),
                    valueColor: AppColors.success,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  /// A volume with one decimal only when it has one: 0.9, 3.
  String _volume(double value) =>
      MoneyFormat.number(value, decimals: value == value.roundToDouble() ? 0 : 1);
}
