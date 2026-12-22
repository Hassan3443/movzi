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
import '../../../data/state/session_controller.dart';
import '../../../data/models/user.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/money_text.dart';
import '../../shared/price_breakdown_card.dart';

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

  /// Whether the load is going to the person booking it. On by default, because
  /// most customers are sending the goods to themselves, and asking them to type
  /// their own name and number again on the last screen is the most common place
  /// people give up on a booking form.
  bool _selfReceiver = true;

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

    // The switch starts on the truth already in the draft: an empty receiver, or
    // one that is the signed-in customer, means "me". Anything else was typed for
    // someone else and the switch must not claim otherwise.
    final User? user = ref.read(currentUserProvider);
    final String typed = draft.receiverName.trim();
    _selfReceiver = typed.isEmpty || (user != null && typed == user.displayName.trim());
    if (_selfReceiver && user != null && !draft.hasReceiver) {
      // Fill after the first frame: writing to the provider during build is a
      // setState during build, and it would also rebuild the sheet mid-layout.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _name.text = user.displayName;
        _phone.text = user.phone;
        ref
            .read(requestFlowProvider.notifier)
            .setReceiver(name: user.displayName, phone: user.phone);
      });
    }
  }

  /// Switching to "someone else" clears the customer's own details: leaving them
  /// in the fields made it look as though the load were already addressed to
  /// whoever was about to be typed over them.
  void _setSelfReceiver(bool value) {
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final User? user = ref.read(currentUserProvider);
    setState(() => _selfReceiver = value);
    if (value) {
      final String name = user?.displayName ?? '';
      final String phone = user?.phone ?? '';
      _name.text = name;
      _phone.text = phone;
      controller.setReceiver(name: name, phone: phone);
    } else {
      _name.clear();
      _phone.clear();
      controller.setReceiver(name: '', phone: '');
    }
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
        // The confirm bar floats over this list; the price has to end above it.
        AppSpacing.stickyAction,
      ),
      children: <Widget>[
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
              // An edit belongs beside the thing it edits. The three buttons used
              // to sit in a row above the summary - «تعديل · هتنقل إيه؟» and its two
              // neighbours - so the customer had to work out which one changed which
              // line below.
              _EditHeading(
                title: l10n.reviewCargo,
                onEdit: widget.onEdit == null ? null : () => widget.onEdit!(0),
              ),
              for (final QuoteItemDraft item in draft.items)
                DetailRow(
                  label: StepWhat.categoryLabel(l10n, item.category),
                  value: _count(l10n, item.category, item.quantity),
                ),
              const SizedBox(height: AppSpacing.sm),
              _EditHeading(
                title: l10n.reviewAddresses,
                onEdit: widget.onEdit == null ? null : () => widget.onEdit!(1),
              ),
              DetailRow(
                label: l10n.pickupLabelShort,
                value: _place(draft.pickupZone?.displayName(l10n.isArabic), draft.pickupAddress),
              ),
              DetailRow(
                label: l10n.dropoffLabelShort,
                value: _place(draft.dropoffZone?.displayName(l10n.isArabic), draft.dropoffAddress),
              ),
              const SizedBox(height: AppSpacing.sm),
              _EditHeading(
                title: l10n.reviewTime,
                onEdit: widget.onEdit == null ? null : () => widget.onEdit!(2),
              ),
              DetailRow(
                // The heading above already asks the question; the row answers it.
                label: l10n.whenRow,
                value: draft.scheduledNow
                    ? l10n.whenNow
                    : CairoDate.dateTime(draft.scheduledAt!, arabic: l10n.isArabic),
              ),
              if (vehicle != null)
                // The label names the field; the price is on its own card below.
                // «العربية وتكلفة النقلة» wrapped to three lines here and its last
                // line «النقلة» landed beside «ربع نقل», reading as «ربع نقل النقلة».
                DetailRow(label: l10n.vehicleShort, value: vehicle.name(arabic: l10n.isArabic)),

              if (draft.needsLoadingHelp) DetailRow(label: l10n.loadingHelp, value: l10n.confirm),
              if (draft.stairsFloors > 0)
                DetailRow(label: l10n.stairsLabel, value: '${draft.stairsFloors}'),
            ],
          ),
        ),
        // The itemised cost sits on the review itself: the page is the last look
        // before the money, and a breakdown that only exists one step back is a
        // number the customer has to remember rather than read.
        if (quote != null && draft.effectiveVehicleCode == quote.vehicle.code) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          PriceBreakdownCard(quote: quote, arabic: l10n.isArabic),
        ],
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.receiverName,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SwitchListTile(
                value: _selfReceiver,
                onChanged: _setSelfReceiver,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.iamReceiver, style: theme.textTheme.bodyLarge),
                subtitle: Text(
                  _selfReceiver ? l10n.iamReceiverHint : l10n.receiverElseHint,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
              ),
              if (_selfReceiver) ...<Widget>[
                // The card is already titled «اسم المستلم», so the rows inside
                // it name the field in one word: at 320 the longer labels wrapped
                // onto two lines beside a one-line value.
                DetailRow(label: l10n.receiverNameRow, value: draft.receiverName),
                // The number is LTR inside an Arabic row: without isolation the
                // leading + jumps to the end and the receiver's number reads
                // "201000000010+" on the last screen before payment.
                DetailRow(
                  label: l10n.receiverPhoneRow,
                  value: isolateLtr(draft.receiverPhone),
                ),
              ] else ...<Widget>[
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
          title: l10n.cancelPolicyTitle,
          child: Text(l10n.cancelPolicyBody, style: theme.textTheme.bodyMedium),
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

  /// A count in words where Arabic has a word for it: "قطعة واحدة" reads as a
  /// quantity, "العدد 1" reads as a field in a database.
  String _pieces(AppLocalizations l10n, int count) {
    return l10n.countedPieces(count);
  }

  /// The count in the kind's own unit. The row's label is the kind ("كراتين"),
  /// so a value of "قطعة واحدة" next to it read as a contradiction: one piece
  /// of what, when the label already says boxes. One carton is "كرتونة واحدة".
  String _count(AppLocalizations l10n, String category, int count) {
    switch (category) {
      case 'furniture':
        return l10n.countedUnit(
          count,
          one: l10n.unitFurnitureOne,
          two: l10n.unitFurnitureTwo,
          few: l10n.unitFurnitureFew('$count'),
          many: l10n.unitFurnitureMany('$count'),
        );
      case 'appliance':
        return l10n.countedUnit(
          count,
          one: l10n.unitApplianceOne,
          two: l10n.unitApplianceTwo,
          few: l10n.unitApplianceFew('$count'),
          many: l10n.unitApplianceMany('$count'),
        );
      case 'cartons':
        return l10n.countedUnit(
          count,
          one: l10n.unitCartonOne,
          two: l10n.unitCartonTwo,
          few: l10n.unitCartonFew('$count'),
          many: l10n.unitCartonMany('$count'),
        );
      default:
        return _pieces(l10n, count);
    }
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

/// A section of the review with the way back to the step that fills it.
///
/// The link is inside the section rather than in a strip above the summary: a
/// customer checking the addresses presses the edit next to the addresses, not one
/// of three identical buttons that all look the same.
class _EditHeading extends StatelessWidget {
  const _EditHeading({required this.title, this.onEdit});

  final String title;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (onEdit != null)
          TextButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_rounded, size: AppSpacing.iconSm),
            label: Text(l10n.edit),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            ),
          ),
      ],
    );
  }
}
