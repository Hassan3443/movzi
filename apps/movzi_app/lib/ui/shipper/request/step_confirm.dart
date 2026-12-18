import 'step_what.dart';
import '../../shared/bidi.dart';
import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/vehicle_classes.dart';
import '../../../core/formatting/cairo_date.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/quote.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/money_text.dart';

import '../../shared/section_card.dart';

/// The last look before the money, shown as a sheet over the price step.
///
/// Everything the customer is about to commit to is on one page: the route,
/// the time, the vehicle, the total, who receives it, and how they pay.
class StepConfirm extends ConsumerStatefulWidget {
  const StepConfirm({this.onEdit, super.key});

  /// Jump back to the step that owns one section of this review, so a customer
  /// who spots the wrong address here does not have to walk the whole flow again
  /// to change it. The sheet closes and the flow returns to the review when that
  /// step is saved, which is what "تعديل لكل قسم" asks for.
  final void Function(int step)? onEdit;

  @override
  ConsumerState<StepConfirm> createState() => _StepConfirmState();
}

class _StepConfirmState extends ConsumerState<StepConfirm> {
  Timer? _countdown;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    final RequestDraft draft = ref.read(requestFlowProvider);
    _countdown = Timer.periodic(AppContent.clockTick, (timer) {
      if (draft.quote?.isExpired != false) timer.cancel();
      if (mounted) setState(() {});
    });
    _name.text = draft.receiverName;
    _phone.text = draft.receiverPhone;
    _notes.text = draft.notes;
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final Quote? quote = draft.quote;
    final VehicleClassInfo? vehicle = VehicleCatalog.byCode(quote?.vehicle.code ?? '');

    return ListView(
      // Room at the end so the last card in the sheet never meets the booking button.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.xl,
      ),
      children: <Widget>[
        Text(l10n.confirmSubtitle, style: theme.textTheme.bodyMedium),
        // One edit per section rather than one for the whole review: the route,
        // the time and the load are decided on three different steps, and an
        // edit that guessed which one you meant would send half the customers to
        // the wrong screen.
        if (widget.onEdit != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final (String label, int step) in <(String, int)>[
                  (l10n.stepWhat, 0),
                  (l10n.stepWhere, 1),
                  (l10n.stepWhen, 2),
                ])
                  ActionChip(
                    avatar: const Icon(Icons.edit_rounded, size: AppSpacing.iconSm),
                    label: Text('${l10n.edit} · $label'),
                    onPressed: () => widget.onEdit!(step),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.summaryTitle,
          // No quote yet means no price yet. Showing draft.total here printed
          // "0 ج.م" next to the summary of a move nobody had priced, which reads
          // as a free trip rather than as a price still being worked out.
          trailing: quote == null
              ? Text(l10n.pricePending,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted))
              : MoneyText(
                  quote.total,
                  arabic: l10n.isArabic,
                  style: theme.textTheme.titleMedium,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DetailRow(
                label: l10n.pickupLabelShort,
                value: _place(draft.pickupZone?.displayName(l10n.isArabic), draft.pickupAddress),
              ),
              DetailRow(
                label: l10n.dropoffLabelShort,
                value: _place(draft.dropoffZone?.displayName(l10n.isArabic), draft.dropoffAddress),
              ),
              DetailRow(
                label: l10n.stepWhen,
                value: draft.scheduledNow
                    ? l10n.whenNow
                    : CairoDate.dateTime(draft.scheduledAt!, arabic: l10n.isArabic),
              ),
              if (vehicle != null)
                DetailRow(label: l10n.stepPrice, value: vehicle.name(arabic: l10n.isArabic)),
              // One row per kind of item: the kind as the label and how many of
              // it as the value. Joined into one line, two sofas and four
              // cartons came out as "أثاث، كراتين" with no count at all, and the
              // customer could not check the quantity before booking.
              for (final QuoteItemDraft item in draft.items)
                DetailRow(
                  label: StepWhat.categoryLabel(l10n, item.category),
                  value: l10n.itemCount('${item.quantity}'),
                ),
              if (draft.needsLoadingHelp) DetailRow(label: l10n.loadingHelp, value: l10n.confirm),
              if (draft.stairsFloors > 0)
                DetailRow(label: l10n.stairsLabel, value: '${draft.stairsFloors}'),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.receiverName,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.receiverName,
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                onChanged: (String value) => controller.setReceiver(name: value),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                  LengthLimitingTextInputFormatter(AppLimits.phoneLength),
                ],
                decoration: InputDecoration(
                  labelText: l10n.receiverPhone,
                  hintText: l10n.phoneHint,
                  prefixIcon: const Icon(Icons.phone_iphone_rounded),
                ),
                onChanged: (String value) => controller.setReceiver(phone: value),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.paymentMethod,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _PaymentOption(
                selected: draft.paymentMethod == 'cod',
                icon: Icons.payments_outlined,
                title: l10n.payCash,
                subtitle: l10n.payCashHint,
                onTap: () => controller.setPaymentMethod('cod'),
              ),
              const SizedBox(height: AppSpacing.sm),
              _PaymentOption(
                selected: false,
                enabled: false,
                icon: Icons.credit_card_rounded,
                title: l10n.payOnline,
                subtitle: l10n.payOnlineUnavailable,
                onTap: null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.notesLabel,
          child: TextField(
            controller: _notes,
            minLines: AppContent.notesMin,
            maxLines: AppContent.notesLines,
            decoration: InputDecoration(hintText: l10n.notesHint),
            onChanged: controller.setNotes,
          ),
        ),
        if (quote != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              const Icon(Icons.timer_outlined, size: AppSpacing.md, color: AppColors.inkMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                  child: Text(
                quote.isExpired
                    ? l10n.quoteExpired
                    : l10n.quoteExpiresIn(
                        CairoDate.countdown(quote.expiresAt, arabic: l10n.isArabic),
                      ),
                style: theme.textTheme.bodySmall,
              )),
            ],
          ),
        ],
      ],
    );
  }

  String _place(String? zone, String address) {
    final String cleanAddress = isolateValue(address.trim());
    if (cleanAddress.isEmpty) {
      return zone ?? '';
    }
    if (zone == null) {
      return cleanAddress;
    }
    // The address chosen on the map step usually ends with the district
    // ("21 شارع عباس العقاد، مدينة نصر"), so prefixing the district printed the
    // same place twice on one line. Only add it when it is not already there.
    if (cleanAddress.contains(zone.trim())) {
      return cleanAddress;
    }
    return '$zone · $cleanAddress';
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final bool selected;
  final bool enabled;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Opacity(
      opacity: enabled ? AppSpacing.visible : AppSpacing.disabled,
      child: Material(
        color: selected ? AppColors.limeTint : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(
                color: selected ? AppColors.deepGreen : AppColors.divider,
                width: selected ? AppSpacing.micro : AppSpacing.hairline,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, color: AppColors.deepGreen),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.micro),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (selected) const Icon(Icons.check_circle_rounded, color: AppColors.deepGreen),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
