import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/models/job.dart';
import '../../../data/local/address_book.dart';
import '../../../data/models/zone.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../data/state/zones_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/async_state_view.dart';
import '../../shared/section_card.dart';
import '../../shared/tracking_map.dart';
import '../../shared/responsive_sheet.dart';

/// Step 2: the two areas and the two addresses.
///
/// The area drives the price; the street text is what the driver needs and is
/// withheld from them until they accept, which is why it is asked for here
/// rather than at the door.
class StepWhere extends ConsumerStatefulWidget {
  const StepWhere({super.key});

  @override
  ConsumerState<StepWhere> createState() => _StepWhereState();
}

class _StepWhereState extends ConsumerState<StepWhere> {
  final TextEditingController _pickup = TextEditingController();
  final TextEditingController _dropoff = TextEditingController();
  final AddressBook _book = AddressBook();

  /// Only addresses the customer answered yes to. Empty until then, which is the
  /// point: a first booking has no chips and no surprises (audit page 6).
  List<SavedAddress> _saved = <SavedAddress>[];

  @override
  void initState() {
    super.initState();
    final RequestDraft draft = ref.read(requestFlowProvider);
    _pickup.text = draft.pickupAddress;
    _dropoff.text = draft.dropoffAddress;
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final List<SavedAddress> saved = await _book.list();
    if (!mounted) {
      return;
    }
    setState(() => _saved = saved);
  }

  /// Fills the zone and the street from a kept address. The zone is looked up in
  /// the catalogue rather than trusted from the saved copy, so a zone that has
  /// since been renamed or retired fills nothing instead of quoting the wrong price.
  void _useSaved(SavedAddress address, {required bool isPickup}) {
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    Zone? zone;
    for (final Zone z in zones) {
      if (z.id == address.zoneId) {
        zone = z;
        break;
      }
    }
    if (zone == null) {
      return;
    }
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    if (isPickup) {
      _pickup.text = address.text;
      controller.setPickup(zone, address.text);
    } else {
      _dropoff.text = address.text;
      controller.setDropoff(zone, address.text);
    }
  }

  Widget _savedChips(AppLocalizations l10n, {required bool isPickup}) {
    if (_saved.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xxs,
        children: <Widget>[
          for (final SavedAddress address in _saved)
            ActionChip(
              avatar: const Icon(Icons.bookmark_outline_rounded, size: AppSpacing.iconSm),
              label: Text(address.text,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              tooltip: l10n.addressUseSaved(address.text),
              onPressed: () => _useSaved(address, isPickup: isPickup),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pickup.dispose();
    _dropoff.dispose();
    super.dispose();
  }

  Future<void> _chooseZone({required bool isPickup}) async {
    final Zone? zone = await showSheet<Zone>(
      context,
      isScrollControlled: true,
      builder: (BuildContext context) => const _ZonePickerSheet(),
    );
    if (zone == null) {
      return;
    }
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    if (isPickup) {
      controller.setPickup(zone, _pickup.text.trim());
    } else {
      controller.setDropoff(zone, _dropoff.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final bool sameZone = draft.pickupZone != null &&
        draft.dropoffZone != null &&
        draft.pickupZone!.id == draft.dropoffZone!.id;
    // Both ends on one map, from the zone centres the catalogue already carries. It draws
    // whatever is chosen so far, so the step shows the shape of the move while the two
    // zones are being picked rather than only at the end.
    LatLng? point(Zone? zone) => zone == null ? null : LatLng(zone.lat, zone.lng);
    final LatLng? pickupPoint = point(draft.pickupZone);
    final LatLng? dropoffPoint = point(draft.dropoffZone);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: <Widget>[
        Text(l10n.whereSubtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.pickupLabel,
          highlighted: draft.pickupZone == null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ZoneField(
                zone: draft.pickupZone,
                hint: l10n.pickupHint,
                icon: Icons.trip_origin_rounded,
                onTap: () => _chooseZone(isPickup: true),
              ),
              const SizedBox(height: AppSpacing.sm),
              _savedChips(l10n, isPickup: true),
              TextField(
                controller: _pickup,
                textDirection: RegExp(r'^[^a-zA-Z\u0621-\u064A]*[a-zA-Z]').hasMatch(_pickup.text)
                    ? TextDirection.ltr
                    : null,
                maxLines: AppContent.addressLines,
                minLines: 1,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: l10n.pickupAddressLabel,
                  hintText: l10n.pickupAddressHint,
                  prefixIcon: const Icon(Icons.home_work_outlined),
                ),
                onChanged: controller.setPickupAddress,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.dropoffLabel,
          highlighted: draft.pickupZone != null && draft.dropoffZone == null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ZoneField(
                zone: draft.dropoffZone,
                hint: l10n.dropoffHint,
                icon: Icons.place_rounded,
                onTap: () => _chooseZone(isPickup: false),
              ),
              const SizedBox(height: AppSpacing.sm),
              _savedChips(l10n, isPickup: false),
              TextField(
                controller: _dropoff,
                textDirection: RegExp(r'^[^a-zA-Z\u0621-\u064A]*[a-zA-Z]').hasMatch(_dropoff.text)
                    ? TextDirection.ltr
                    : null,
                maxLines: AppContent.addressLines,
                minLines: 1,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.dropoffAddressLabel,
                  hintText: l10n.dropoffAddressHint,
                  prefixIcon: const Icon(Icons.business_rounded),
                ),
                onChanged: controller.setDropoffAddress,
              ),
            ],
          ),
        ),
        if (sameZone) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              const Icon(Icons.info_outline_rounded, size: AppSpacing.md, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.sameZoneWarning,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
                ),
              ),
            ],
          ),
        ],
        if (pickupPoint != null || dropoffPoint != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          TrackingMap(
            track: const <JobLocation>[],
            pickup: pickupPoint,
            dropoff: dropoffPoint,
            // Context for the two stops, not the point of the step: at the
            // preview height the map was cut by the fold and its caption fell
            // off the screen, so the step never looked finished.
            height: AppSpacing.mapHero,
          ),
          if (pickupPoint != null && dropoffPoint != null)
            Text(l10n.routeHint, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _ZoneField extends StatelessWidget {
  const _ZoneField({
    required this.zone,
    required this.hint,
    required this.icon,
    required this.onTap,
  });

  final Zone? zone;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Material(
      color: AppColors.offWhite,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: AppSpacing.iconMd, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  zone == null ? hint : zone!.label(arabic: l10n.isArabic),
                  style: zone == null
                      ? theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted)
                      : theme.textTheme.titleSmall,
                ),
              ),
              const Icon(Icons.expand_more_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZonePickerSheet extends ConsumerStatefulWidget {
  const _ZonePickerSheet();

  @override
  ConsumerState<_ZonePickerSheet> createState() => _ZonePickerSheetState();
}

class _ZonePickerSheetState extends ConsumerState<_ZonePickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<Zone>> zones = ref.watch(zonesProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: AppSpacing.sheetStart,
      maxChildSize: AppSpacing.sheetMax,
      builder: (BuildContext context, ScrollController scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.none,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: AppSpacing.iconHero,
                  height: AppSpacing.xxs,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(AppSpacing.micro),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.selectZone, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _search,
                autofocus: false,
                decoration: InputDecoration(
                  hintText: l10n.zoneSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onChanged: (String value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: AsyncStateView<List<Zone>>(
                  value: zones,
                  onRetry: () => ref.invalidate(zonesProvider),
                  isEmpty: (List<Zone> data) => data.isEmpty,
                  emptyTitle: l10n.emptyTitle,
                  emptyBody: l10n.emptyBody,
                  builder: (BuildContext context, List<Zone> data) {
                    final List<Zone> filtered = filterZones(data, _query);
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          l10n.emptyTitle,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: AppSpacing.hairline),
                      itemBuilder: (BuildContext context, int index) {
                        final Zone zone = filtered[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(zone.displayName(l10n.isArabic)),
                          // The city is stored in Latin. An Arabic screen that prints
                          // "Cairo" under "المعادي" is mixing scripts in one row, and the
                          // zone name already carries the city, so Arabic drops it.
                          subtitle: l10n.isArabic ? null : Text(zone.city),
                          // chevron_right mirrors itself in a right-to-left layout, so
                          // one icon points the right way in both: forward is right in
                          // English and left in Arabic. A fixed chevron_left pointed
                          // backwards in Arabic.
                          trailing:
                              const Icon(Icons.chevron_right_rounded, size: AppSpacing.iconSm),
                          onTap: () => Navigator.of(context).pop(zone),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
