import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/models/job.dart';
import '../../../data/models/zone.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../data/state/zones_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/async_state_view.dart';
import '../../shared/section_card.dart';
import '../../shared/tracking_map.dart';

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

  @override
  void initState() {
    super.initState();
    final RequestDraft draft = ref.read(requestFlowProvider);
    _pickup.text = draft.pickupAddress;
    _dropoff.text = draft.dropoffAddress;
  }

  @override
  void dispose() {
    _pickup.dispose();
    _dropoff.dispose();
    super.dispose();
  }

  Future<void> _chooseZone({required bool isPickup}) async {
    final Zone? zone = await showModalBottomSheet<Zone>(
      context: context,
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
    final List<Zone> zones = ref.watch(zonesProvider).valueOrNull ?? const <Zone>[];
    final LatLng? pickupPoint = zoneLatLng(zones, draft.pickupZone?.id);
    final LatLng? dropoffPoint = zoneLatLng(zones, draft.dropoffZone?.id);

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
              TextField(
                controller: _pickup,
                maxLines: 3,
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
              TextField(
                controller: _dropoff,
                maxLines: 3,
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
              const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.warning),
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
            height: 200,
          ),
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
              Icon(icon, size: 20, color: AppColors.deepGreen),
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
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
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
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (BuildContext context, int index) {
                        final Zone zone = filtered[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(zone.displayName(l10n.isArabic)),
                          subtitle: Text(zone.city),
                          // chevron_right mirrors itself in a right-to-left layout, so
                          // one icon points the right way in both: forward is right in
                          // English and left in Arabic. A fixed chevron_left pointed
                          // backwards in Arabic.
                          trailing: const Icon(Icons.chevron_right_rounded, size: 18),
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
