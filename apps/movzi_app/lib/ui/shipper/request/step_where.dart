import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/formatting/address_floor.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/job.dart';
import '../../../data/local/address_book.dart';
import '../../../data/models/zone.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../data/state/zones_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/async_state_view.dart';
import '../../shared/bidi.dart';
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

  /// Floor and lift at each end. They are the driver's information at the door,
  /// not a price input: the server prices one floor count for the move.
  int _pickupFloor = 0;
  bool _pickupLift = false;
  int _dropoffFloor = 0;
  bool _dropoffLift = false;

  @override
  void initState() {
    super.initState();
    final RequestDraft draft = ref.read(requestFlowProvider);
    _pickupFloor = draft.pickupFloor;
    _pickupLift = draft.pickupLift;
    _dropoffFloor = draft.dropoffFloor;
    _dropoffLift = draft.dropoffLift;
    _pickup.text = draft.pickupAddress;
    _dropoff.text = draft.dropoffAddress;
    // A draft that came back from another step can already carry a floor in
    // its text; it is read once here so the selector agrees from the start.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reconcileFloor(isPickup: true, field: _pickup);
      _reconcileFloor(isPickup: false, field: _dropoff);
    });
    _loadSaved();
  }

  /// The floor belongs to the selector, so a floor written into the address is
  /// read out of it and put there. Without this the screen can say «الدور
  /// الثالث» in the text and «أرضي» in the selector at the same time (Hassan,
  /// section 12: avoid contradictory address information).
  void _saveAccess() {
    if (_pickupFloor == 0) _pickupLift = false;
    if (_dropoffFloor == 0) _dropoffLift = false;
    ref.read(requestFlowProvider.notifier).setAccess(
      pickup: _pickupFloor, dropoff: _dropoffFloor,
      pickupLift: _pickupLift, dropoffLift: _dropoffLift,
    );
  }

  void _reconcileFloor({
    required bool isPickup,
    required TextEditingController field,
    bool rebuild = true,
  }) {
    final int? written = AddressFloor.read(field.text);
    if (written == null) {
      return;
    }
    final String clean = AddressFloor.strip(field.text);
    if (clean == field.text) {
      return;
    }
    field.value = TextEditingValue(
      text: clean,
      selection: TextSelection.collapsed(offset: clean.length),
    );
    void apply() {
      if (isPickup) {
        _pickupFloor = written;
      } else {
        _dropoffFloor = written;
      }
    }

    if (rebuild) {
      setState(apply);
    } else {
      apply();
    }
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    _saveAccess();
    if (isPickup) {
      controller.setPickupAddress(clean);
    } else {
      controller.setDropoffAddress(clean);
    }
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
    // A kept address can carry a floor from when it was saved.
    _reconcileFloor(isPickup: isPickup, field: isPickup ? _pickup : _dropoff);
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
              // A saved address starts with a building number, and a leading
              // digit in an Arabic chip lands on the wrong edge: the first-strong
              // isolate keeps the number with the street it belongs to.
              label: Text(isolateValue(address.text),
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
    LatLng? point(Zone? zone) => zone == null ? null : LatLng(zone.lat, zone.lng);
    final LatLng? pickupPoint = point(draft.pickupZone);
    final LatLng? dropoffPoint = point(draft.dropoffZone);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        // The next-step bar floats over this list; the last card has to end
        // above it (Hassan, section 12).
        AppSpacing.stickyAction,
      ),
      children: <Widget>[
        // One surface for the whole route. Two cards said «مكان التحميل» and
        // «مكان التسليم» twice each and pushed the map off the fold; one card
        // with a line between the two ends reads as the single thing it is.
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _RouteEnd(
                marker: Icons.trip_origin_rounded,
                filled: false,
                label: l10n.pickupLabel,
                zone: draft.pickupZone,
                hint: l10n.pickupHint,
                highlighted: draft.pickupZone == null,
                onTap: () => _chooseZone(isPickup: true),
              ),
              // The connector, drawn rather than implied: two rows with nothing
              // between them read as two unrelated fields.
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: AppSpacing.micro,
                      height: AppSpacing.md,
                      color: AppColors.divider,
                    ),
                    const Spacer(),
                    // A swap that reads as a control: a bordered disc at the
                    // 48 touch target, not a floating glyph between two
                    // sections (Hassan, section 12).
                    Material(
                      color: AppColors.surface,
                      shape: const CircleBorder(
                          side: BorderSide(color: AppColors.outline)),
                      child: IconButton(
                        onPressed: () {
                          controller.swapEnds();
                          final RequestDraft swapped = ref.read(requestFlowProvider);
                          setState(() {
                            _pickup.text = swapped.pickupAddress;
                            _dropoff.text = swapped.dropoffAddress;
                            _pickupFloor = swapped.pickupFloor;
                            _dropoffFloor = swapped.dropoffFloor;
                            _pickupLift = swapped.pickupLift;
                            _dropoffLift = swapped.dropoffLift;
                          });
                        },
                        icon: const Icon(Icons.swap_vert_rounded,
                            size: AppSpacing.iconMd, color: AppColors.deepGreen),
                        tooltip: l10n.swapEnds,
                        constraints: const BoxConstraints(
                            minWidth: AppSpacing.touchMin,
                            minHeight: AppSpacing.touchMin),
                      ),
                    ),
                  ],
                ),
              ),
              _RouteEnd(
                marker: Icons.place_rounded,
                filled: true,
                label: l10n.dropoffLabel,
                zone: draft.dropoffZone,
                hint: l10n.dropoffHint,
                highlighted: draft.pickupZone != null && draft.dropoffZone == null,
                onTap: () => _chooseZone(isPickup: false),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.pickupDetailsTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _savedChips(l10n, isPickup: true),
              _AddressField(
                controller: _pickup,
                label: l10n.pickupAddressLabel,
                hint: l10n.pickupAddressHint,
                icon: Icons.home_work_outlined,
                onChanged: (String text) {
                  controller.setPickupAddress(text);
                  _reconcileFloor(isPickup: true, field: _pickup);
                },
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.xs),
              _AccessRow(
                floor: _pickupFloor,
                elevator: _pickupLift,
                onFloor: (int value) { setState(() => _pickupFloor = value); _saveAccess(); },
                onElevator: (bool value) { setState(() => _pickupLift = value); _saveAccess(); },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SectionCard(
          title: l10n.dropoffDetailsTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _savedChips(l10n, isPickup: false),
              _AddressField(
                controller: _dropoff,
                label: l10n.dropoffAddressLabel,
                hint: l10n.dropoffAddressHint,
                icon: Icons.business_rounded,
                onChanged: (String text) {
                  controller.setDropoffAddress(text);
                  _reconcileFloor(isPickup: false, field: _dropoff);
                },
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: AppSpacing.xs),
              _AccessRow(
                floor: _dropoffFloor,
                elevator: _dropoffLift,
                onFloor: (int value) { setState(() => _dropoffFloor = value); _saveAccess(); },
                onElevator: (bool value) { setState(() => _dropoffLift = value); _saveAccess(); },
              ),
              if (draft.stairsFloors > 40)
                Text(l10n.isArabic ? 'الحد الأقصى 40 دور سلالم للعنوانين مع بعض' : 'Maximum 40 stair floors across both addresses.',
                    style: const TextStyle(color: AppColors.danger)),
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
            height: AppSpacing.mapHero,
          ),
          // Said plainly, because the two pins are the centre of an area, not a
          // building: the customer must not read them as a doorstep.
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(l10n.mapApproximate, style: theme.textTheme.bodySmall),
          ),
          if (pickupPoint != null && dropoffPoint != null)
            Text(l10n.routeHint, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// One end of the route: the marker, the label, and the area it resolved to.
class _RouteEnd extends StatelessWidget {
  const _RouteEnd({
    required this.marker,
    required this.filled,
    required this.label,
    required this.zone,
    required this.hint,
    required this.highlighted,
    required this.onTap,
  });

  final IconData marker;
  final bool filled;
  final String label;
  final Zone? zone;
  final String hint;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool arabic = l10n.isArabic;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            Icon(marker,
                size: AppSpacing.iconMd,
                color: filled ? AppColors.deepGreen : AppColors.inkMuted),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
                  Text(
                    zone == null ? hint : zone!.displayName(arabic),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: zone == null && highlighted ? AppColors.danger : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded, size: AppSpacing.iconMd, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// Street and building number for one end.
class _AddressField extends StatelessWidget {
  const _AddressField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.onChanged,
    required this.textInputAction,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final ValueChanged<String> onChanged;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textDirection: RegExp(r'^[^a-zA-Z\u0621-\u064A]*[a-zA-Z]').hasMatch(controller.text)
          ? TextDirection.ltr
          : null,
      maxLines: AppContent.addressLines,
      minLines: 1,
      textInputAction: textInputAction,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
      ),
      onChanged: onChanged,
    );
  }
}

/// Floor and lift for one end. Both are information the driver needs at the
/// door; neither is priced, because the server prices one floor count for the
/// whole move and inventing a second charge here would quote a number it will
/// not honour.
class _AccessRow extends StatelessWidget {
  const _AccessRow({
    required this.floor,
    required this.elevator,
    required this.onFloor,
    required this.onElevator,
  });

  final int floor;
  final bool elevator;
  final ValueChanged<int> onFloor;
  final ValueChanged<bool> onElevator;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(l10n.floorLabel, style: theme.textTheme.bodyMedium)),
            DropdownButton<int>(
              value: floor,
              underline: const SizedBox.shrink(),
              items: <DropdownMenuItem<int>>[
                for (int i = 0; i <= AppLimits.floors; i++)
                  DropdownMenuItem<int>(value: i, child: Text(i == 0 ? l10n.floorGround : l10n.floorNumber('$i'))),
              ],
              onChanged: (int? value) {
                if (value != null) onFloor(value);
              },
            ),
          ],
        ),
        // Ground floor has no lift to ask about. The question stayed on screen
        // at «الدور الأرضي» and made the address read as contradictory: a lift
        // in a flat on the ground (Hassan, section 12).
        if (floor > 0)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(l10n.elevatorQuestion, style: theme.textTheme.bodyMedium),
              ),
              Switch.adaptive(value: elevator, onChanged: onElevator),
            ],
          ),
      ],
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
