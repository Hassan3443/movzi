import 'dart:io' show Platform;

import 'package:movzi_app/core/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/local/driver_prefs.dart';
import '../../l10n/app_localizations.dart';
import '../shared/section_card.dart';

/// The device-local choices, read once and written on tap. Nothing here goes
/// to the server: a nav app and an alert sound belong to the phone.
class DriverPrefsController extends StateNotifier<DriverPrefsValue> {
  DriverPrefsController(this._prefs) : super(const DriverPrefsValue()) {
    load();
  }

  final DriverPrefs _prefs;

  Future<void> load() async {
    final String nav = await _prefs.navApp();
    final String sound = await _prefs.notificationSound();
    state = DriverPrefsValue(navApp: nav, sound: sound);
  }

  Future<void> setNavApp(String value) async {
    state = state.copyWith(navApp: value);
    await _prefs.setNavApp(value);
  }

  Future<void> setSound(String value) async {
    state = state.copyWith(sound: value);
    await _prefs.setNotificationSound(value);
  }
}

final StateNotifierProvider<DriverPrefsController, DriverPrefsValue> driverPrefsProvider =
    StateNotifierProvider<DriverPrefsController, DriverPrefsValue>((Ref ref) {
  return DriverPrefsController(DriverPrefs());
});

class DriverPreferencesScreen extends ConsumerWidget {
  const DriverPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final DriverPrefsValue value = ref.watch(driverPrefsProvider);
    final DriverPrefsController ctrl = ref.read(driverPrefsProvider.notifier);
    // Apple Maps only exists on Apple platforms. Offering it on Android is a row
    // that cannot do what it says, so it is not there at all.
    final bool appleMaps = !kIsWeb && (Platform.isIOS || Platform.isMacOS);

    Widget choice({
      required String label,
      required String selected,
      required Map<String, String> options,
      required ValueChanged<String> onPick,
    }) {
      return SectionCard(
        title: label,
        child: Column(
          children: <Widget>[
            for (final MapEntry<String, String> option in options.entries)
              RadioListTile<String>(
                value: option.key,
                groupValue: selected,
                contentPadding: EdgeInsets.zero,
                title: Text(option.value, style: text.bodyMedium),
                onChanged: (String? picked) {
                  if (picked != null) onPick(picked);
                },
              ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.driverPrefsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: <Widget>[
          Text(l.driverPrefsIntro, style: text.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          choice(
            label: l.driverPrefsNav,
            selected: value.navApp,
            options: <String, String>{
              'system': l.driverPrefsNavSystem,
              'google': l.driverPrefsNavGoogle,
              'waze': l.driverPrefsNavWaze,
              if (appleMaps) 'apple': l.driverPrefsNavApple,
            },
            onPick: ctrl.setNavApp,
          ),
          const SizedBox(height: AppSpacing.sm),
          choice(
            label: l.driverPrefsSound,
            selected: value.sound,
            options: <String, String>{
              'default': l.driverPrefsSoundDefault,
              'bell': l.driverPrefsSoundBell,
              'short': l.driverPrefsSoundShort,
              'silent': l.driverPrefsSoundSilent,
            },
            onPick: ctrl.setSound,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l.driverPrefsLocalNote, style: text.bodySmall),
        ],
      ),
    );
  }
}
