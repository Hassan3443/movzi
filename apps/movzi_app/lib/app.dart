import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/tokens.dart';
import 'core/theme/app_theme.dart';
import 'data/state/providers.dart';
import 'data/state/request_flow_controller.dart';
import 'data/state/session_controller.dart';
import 'l10n/app_localizations.dart';
import 'ui/driver/driver_shell.dart';
import 'ui/shared/brand_mark.dart';
import 'ui/shared/login_screen.dart';
import 'ui/ops/ops_shell.dart';
import 'ui/shipper/shipper_shell.dart';

/// The root of both apps. One widget, one flag: the two entry points differ
/// only in [isDriver], which selects the theme and the home surface. Sharing
/// the root means localisation, locale resolution and the auth gate cannot
/// drift between the two.
class MovziApp extends ConsumerWidget {
  const MovziApp({required this.isDriver, this.isOps = false, super.key});

  final bool isDriver;

  /// The reviewer's build: same root, different home.
  final bool isOps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Locale? chosen = ref.watch(localeProvider);
    return MaterialApp(
      title: 'MOVZI',
      builder: (context, child) => _ConnectionFrame(child: child!),
      debugShowCheckedModeBanner: false,
      theme: isDriver ? AppTheme.driver() : AppTheme.shipper(),
      locale: chosen,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        // ignore: deprecated_member_use
        GlobalCupertinoLocalizations.delegate,
      ],
      // Arabic, always, unless the person chose English here. The device language
      // is ignored on purpose: a phone set to English still gets Arabic, because
      // the product speaks Egyptian Arabic and an English browser is not a
      // request for English. Only the toggle on the sign-in and account screens
      // switches language, and that choice is stored.
      localeResolutionCallback: (Locale? device, Iterable<Locale> supported) =>
          chosen ?? const Locale('ar'),
      home: AuthGate(isDriver: isDriver, isOps: isOps),
    );
  }
}

/// Decides what the app shows before any screen: a splash while the stored
/// session is read, the sign-in screen when there is none, the role's shell
/// when there is.
class AuthGate extends ConsumerWidget {
  const AuthGate({required this.isDriver, this.isOps = false, super.key});

  final bool isDriver;
  final bool isOps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);

    switch (session.status) {
      case SessionStatus.booting:
        return const _SplashScreen();
      case SessionStatus.signedOut:
        return LoginScreen(isDriver: isDriver);
      case SessionStatus.signedIn:
        if (isOps) return const OpsShell();
        return isDriver ? const DriverShell() : const ShipperShell();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepGreen,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const MovziMark(size: 96),
            const SizedBox(height: AppSpacing.md),
            Text(
              'MOVZI',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: AppColors.lime,
                    letterSpacing: 4,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SizedBox(
                width: AppSpacing.photo, child: LinearProgressIndicator(color: AppColors.lime)),
          ],
        ),
      ),
    );
  }
}

/// Keeps the Navigator mounted so that failed requests never erase form data.
class _ConnectionFrame extends ConsumerStatefulWidget {
  const _ConnectionFrame({required this.child});
  final Widget child;
  @override
  ConsumerState<_ConnectionFrame> createState() => _ConnectionFrameState();
}

class _ConnectionFrameState extends ConsumerState<_ConnectionFrame> {
  bool checking = false;
  Future<void> _check() async {
    setState(() => checking = true);
    try {
      await ref.read(quoteRepositoryProvider).zones();
    } on Object {
      // The connection indicator stays visible until a response arrives.
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final offline = ref.watch(unreachableProvider);
    // The quote step says the same thing in the space where the price would be,
    // because that is where the customer is looking. Two copies of one failure
    // on one screen read as two problems, so the strip stands down while that
    // screen is explaining it.
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final bool explainedInBody = draft.step == RequestDraft.stepCount - 1 && draft.quoteError != null;
    return Column(children: [
      if (offline && !explainedInBody)
        Material(
            color: AppColors.warningTint,
            child: SafeArea(
                bottom: false,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Row(children: [
                      const Icon(Icons.cloud_off_rounded, color: AppColors.warning),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                          child: Text(l.unreachable, style: Theme.of(context).textTheme.bodySmall)),
                      IconButton(
                          onPressed: checking ? null : _check,
                          tooltip: l.retry,
                          icon: Icon(checking ? Icons.schedule_rounded : Icons.refresh_rounded)),
                    ])))),
      Expanded(
          child:
              MediaQuery.removePadding(context: context, removeTop: offline, child: widget.child))
    ]);
  }
}
