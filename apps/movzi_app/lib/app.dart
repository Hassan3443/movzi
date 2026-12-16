import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/state/providers.dart';
import 'data/state/session_controller.dart';
import 'l10n/app_localizations.dart';
import 'ui/driver/driver_shell.dart';
import 'ui/shared/brand_mark.dart';
import 'ui/shared/login_screen.dart';
import 'ui/shipper/shipper_shell.dart';

/// The root of both apps. One widget, one flag: the two entry points differ
/// only in [isDriver], which selects the theme and the home surface. Sharing
/// the root means localisation, locale resolution and the auth gate cannot
/// drift between the two.
class MovziApp extends ConsumerWidget {
  const MovziApp({required this.isDriver, super.key});

  final bool isDriver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Locale? chosen = ref.watch(localeProvider);
    return MaterialApp(
      title: 'MOVZI',
      debugShowCheckedModeBanner: false,
      theme: isDriver ? AppTheme.driver() : AppTheme.shipper(),
      locale: chosen,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Arabic is the default, not the fallback. A phone set to French, or to
      // Arabic, gets Arabic; only an explicitly English phone gets English.
      localeResolutionCallback: (Locale? device, Iterable<Locale> supported) {
        if (chosen != null) {
          return chosen;
        }
        if (device != null && device.languageCode == 'en') {
          return const Locale('en');
        }
        return const Locale('ar');
      },
      home: AuthGate(isDriver: isDriver),
    );
  }
}

/// Decides what the app shows before any screen: a splash while the stored
/// session is read, the sign-in screen when there is none, the role's shell
/// when there is.
class AuthGate extends ConsumerWidget {
  const AuthGate({required this.isDriver, super.key});

  final bool isDriver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);

    switch (session.status) {
      case SessionStatus.booting:
        return const _SplashScreen();
      case SessionStatus.signedOut:
        return LoginScreen(isDriver: isDriver);
      case SessionStatus.signedIn:
        return isDriver ? const DriverShell() : const ShipperShell();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B3D2E),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const MovziMark(size: 96),
            const SizedBox(height: 14),
            Text(
              'MOVZI',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: AppColors.lime,
                    letterSpacing: 4,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.lime),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
