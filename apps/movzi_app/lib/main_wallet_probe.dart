import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'data/state/providers.dart';
import 'data/state/session_controller.dart';
import 'l10n/app_localizations.dart';
import 'ui/driver/wallet_screen.dart';

/// Mounts one screen, for looking at that screen.
///
/// The wallet is two taps behind the driver's shell, and a tap in a screenshot
/// harness is the least reliable part of the tool. This entry point signs in
/// from the stored session and shows the wallet, so the screen can be read
/// without driving the navigation that its own tests cover.
///
///   flutter run -t lib/main_wallet_probe.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: _Probe()));
}

class _Probe extends ConsumerWidget {
  const _Probe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watching the session starts its restore from storage; without it the API
    // client has no token and every call answers «الجلسة خلصت».
    ref.watch(sessionProvider);
    final Locale? chosen = ref.watch(localeProvider);
    return MaterialApp(
      title: 'MOVZI wallet probe',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.driver(),
      locale: chosen,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const WalletScreen(),
    );
  }
}
