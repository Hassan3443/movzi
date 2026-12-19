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
/// The wallet is behind the driver's shell and a harness tap on the bottom bar
/// is the least reliable step in a screenshot run. This bootstraps the session
/// the way the app does - the restore, then a refresh of the account - and only
/// then shows the wallet, so the screen has a token before its first request.
///
///   flutter run -t lib/main_wallet_probe.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: _Probe()));
}

class _Probe extends ConsumerStatefulWidget {
  const _Probe();

  @override
  ConsumerState<_Probe> createState() => _ProbeState();
}

class _ProbeState extends ConsumerState<_Probe> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() async {
      try {
        await ref.read(sessionProvider.notifier).refreshMe();
      } on Object {
        // No session in storage: the screen will say so itself.
      }
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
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
      home: _ready ? const WalletScreen() : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}
