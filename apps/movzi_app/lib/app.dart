import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/env.dart';
import 'core/product.dart';
import 'core/theme/tokens.dart';
import 'core/theme/app_theme.dart';
import 'data/state/providers.dart';
import 'data/state/request_flow_controller.dart';
import 'data/models/user.dart';
import 'data/state/session_controller.dart';
import 'l10n/app_localizations.dart';
import 'ui/driver/driver_shell.dart';
import 'ui/shared/brand_mark.dart';
import 'ui/shared/login_screen.dart';
import 'ui/ops/ops_shell.dart';
import 'ui/business/business_choice_gate.dart';

/// The root of the app. One product, one install: the surface comes from the
/// account's role, not from which entry point was compiled. [isDriver] is only
/// the look of the sign-in screen before anyone is signed in, so the driver
/// build does not flash a customer's palette at a driver.
class MovziApp extends ConsumerWidget {
  const MovziApp({this.isDriver = false, this.showDemoDoor, super.key});

  /// The pre-sign-in look only. Once someone is signed in, the account decides.
  final bool isDriver;

  /// The hosted demo's door. Null means whatever this build was compiled with,
  /// [Env.isDev]. It is a parameter so a test can exercise the door through the
  /// real root without `--dart-define=MOVZI_DEV=true` on the command line: a
  /// suite that only passes with a flag nobody passes stops running in silence.
  final bool? showDemoDoor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Locale? chosen = ref.watch(localeProvider);
    final SessionState session = ref.watch(sessionProvider);
    // The role comes from the account. The flag above only decides how the app
    // looks before sign-in.
    final UserRole? role = session.user?.role;
    final bool driverLook = role == UserRole.driver || (role == null && isDriver);
    return MaterialApp(
      title: 'MOVZI',
      builder: (context, child) => _ConnectionFrame(child: child!),
      debugShowCheckedModeBanner: false,
      theme: driverLook ? AppTheme.driver() : AppTheme.shipper(),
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
      home: AuthGate(isDriver: isDriver, showDemoDoor: showDemoDoor),
    );
  }
}

/// Decides what the app shows before any screen: a splash while the stored
/// session is read, the sign-in screen when there is none, the role's shell
/// when there is.
class AuthGate extends ConsumerWidget {
  const AuthGate({this.isDriver = false, this.showDemoDoor, super.key});

  /// The app's pre-sign-in look. It only decides which words the sign-in screen
  /// uses; the account decides everything after that.
  final bool isDriver;

  /// Null means the build's own answer, [Env.isDev].
  final bool? showDemoDoor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);

    switch (session.status) {
      case SessionStatus.booting:
        return const _SplashScreen();
      case SessionStatus.signedOut:
        return LoginScreen(
          isDriver: isDriver,
          showDemoDoor: showDemoDoor ?? Env.isDev,
        );
      case SessionStatus.signedIn:
        // The account decides the surface: a driver signing in on the same
        // install lands in the driver shell, ops in the review queue, everyone
        // else in the customer app. No entry point can put someone somewhere
        // their account is not entitled to, and the server refuses the calls
        // either way.
        final UserRole role = session.user?.role ?? UserRole.shipper;
        // The product comes first, then the account. A driver install signs a
        // driver in and nothing else; the customer app never opens the driver's
        // board, and neither of them opens operations. This is the app-level half
        // of the separation; the server's role checks are the half that counts.
        if (Product.isDriverApp && role != UserRole.driver) {
          return const WrongAppScreen(expected: MovziProduct.driver);
        }
        if (Product.isCustomerApp && role == UserRole.driver) {
          return const WrongAppScreen(expected: MovziProduct.customer);
        }
        if (Product.isOpsApp && role != UserRole.ops && role != UserRole.admin) {
          return const WrongAppScreen(expected: MovziProduct.operations);
        }
        switch (role) {
          case UserRole.driver:
            return const DriverShell();
          case UserRole.ops:
          case UserRole.admin:
            return const OpsShell();
          case UserRole.shipper:
            // A person with a company works in the company's workspace; the
            // workspace controller has already dropped one they were removed
            // from, so this only ever opens a company they are in.
            return const BusinessChoiceGate();
        }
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
