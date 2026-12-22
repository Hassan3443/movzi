import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/driver_areas.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/wide_page.dart';

/// The areas a driver takes work in.
///
/// The list is a preference, not a permission: the vehicle class and the
/// approval still decide what he may carry. Narrowing the list only stops
/// offers picked up elsewhere from reaching him, and a move he has already
/// accepted stays on his list whatever he does here.
class DriverAreasScreen extends ConsumerStatefulWidget {
  const DriverAreasScreen({super.key});

  @override
  ConsumerState<DriverAreasScreen> createState() => _DriverAreasScreenState();
}

class _DriverAreasScreenState extends ConsumerState<DriverAreasScreen> {
  bool? _all;
  Set<String>? _selected;
  bool _saving = false;

  void _seed(DriverAreas areas) {
    _all ??= areas.all;
    _selected ??= <String>{...areas.zoneIds};
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool all = _all ?? true;
    final Set<String> selected = _selected ?? <String>{};
    if (!all && selected.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.workAreasEmpty)));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(driverRepositoryProvider).saveAreas(
            all: all,
            zoneIds: selected.toList(growable: false),
          );
      ref.invalidate(driverAreasProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.workAreasSaved)));
      Navigator.of(context).maybePop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool arabic = l10n.isArabic;
    final ThemeData theme = Theme.of(context);
    final AsyncValue<DriverAreas> async = ref.watch(driverAreasProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.workAreasTitle)),
      body: WidePage(
        maxWidth: AppWide.accountPage,
        child: AsyncStateView<DriverAreas>(
          value: async,
          onRetry: () => ref.invalidate(driverAreasProvider),
          builder: (BuildContext context, DriverAreas areas) {
            _seed(areas);
            final bool all = _all ?? areas.all;
            final Set<String> selected = _selected ?? <String>{};
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: <Widget>[
                Text(l10n.workAreasHint, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Column(
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        value: all,
                        title: Text(l10n.workAreasAll),
                        subtitle: Text(l10n.workAreasAllHint),
                        onChanged: (bool value) => setState(() => _all = value),
                      ),
                      const Divider(height: 1),
                      for (final AreaZone zone in areas.zones)
                        CheckboxListTile(
                          value: all ? true : selected.contains(zone.id),
                          onChanged: all
                              ? null
                              : (bool? checked) {
                                  setState(() {
                                    final Set<String> next = <String>{...selected};
                                    if (checked == true) {
                                      next.add(zone.id);
                                    } else {
                                      next.remove(zone.id);
                                    }
                                    _selected = next;
                                  });
                                },
                          title: Text(isolateValue(zone.displayName(arabic))),
                          subtitle: Text(zone.displayCity(l10n.isArabic)),
                          controlAffinity: ListTileControlAffinity.trailing,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.save),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
