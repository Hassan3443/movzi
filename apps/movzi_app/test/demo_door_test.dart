import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/app.dart';
import 'package:movzi_app/core/config/env.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/api/api_exception.dart';
import 'package:movzi_app/data/models/requests.dart';
import 'package:movzi_app/data/models/user.dart';
import 'package:movzi_app/data/repositories/auth_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/session_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The demo door is the only way into the hosted demo (there is no SMS gateway),
/// so every state of it is pinned here: acknowledged on tap, honest while the
/// free instance wakes up, a sentence for each failure, and a way out on success.
class _DemoAuth extends Fake implements AuthRepository {
  _DemoAuth(this.behaviour);

  final Future<AuthSession> Function() behaviour;

  @override
  Future<AuthSession> demoSession(String phone) => behaviour();

  @override
  Future<OtpRequestResult> requestOtp(String phone) async => OtpRequestResult(
        requestId: 'otp_1',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
        codeLength: 6,
      );
}

AuthSession _session() => AuthSession(
      token: 'token',
      user: User.fromJson(<String, Object?>{
        'id': 'usr_shp_mona',
        'name': 'Mona Hassan',
        'phone': '+201000000010',
        'role': 'shipper',
      }),
    );

Widget _app(AuthRepository auth, {bool wholeApp = false, bool? showDoor = true}) => ProviderScope(
      overrides: <Override>[authRepositoryProvider.overrideWithValue(auth)],
      child: wholeApp
          ? MovziApp(showDemoDoor: showDoor)
          : MaterialApp(
              locale: const Locale('ar'),
              debugShowCheckedModeBanner: false,
              localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              theme: AppTheme.shipper(),
              home: Scaffold(body: LoginScreen(showDemoDoor: showDoor ?? Env.isDev)),
            ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'}));

  /// A tall window, so the door at the bottom of the page is on screen when the
  /// test taps it.
  ///
  /// It pumps the app root, not a hand-built LoginScreen. The APK task proved
  /// why: this file used to pass 5/5 with and without MOVZI_DEV, because it
  /// asked for `LoginScreen(showDemoDoor: true)` directly and so never touched
  /// the gate that decides whether a build ships the door at all. A build could
  /// have gone out doorless behind a green suite. Now the only way these pass is
  /// the way the app is actually assembled.
  Future<void> pumpTall(WidgetTester tester, AuthRepository auth, {bool? showDoor = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1100);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(auth, wholeApp: true, showDoor: showDoor));
    await tester.pumpAndSettle();
  }

  testWidgets('the root ships the door exactly when the build is a dev build',
      (WidgetTester tester) async {
    // The gate, checked against whatever this run was compiled with, so the file
    // passes with and without --dart-define=MOVZI_DEV=true and still fails if the
    // root ever hard-codes the door on or off. The behaviour tests below ask for
    // the door explicitly, so they run in either mode.
    await pumpTall(tester, _DemoAuth(() async => _session()), showDoor: null);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('دخول تجريبي'), Env.isDev ? findsOneWidget : findsNothing);
  });

  testWidgets('a dev build really does ship the door', (WidgetTester tester) async {
    // The other half: with the door asked for, the real root shows it. This is
    // the case the hosted demo and the pitch depend on.
    await pumpTall(tester, _DemoAuth(() async => _session()));
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('دخول تجريبي'), findsOneWidget);
  });

  testWidgets('the same screen without the door is what a release build gets',
      (WidgetTester tester) async {
    // The other half of the gate: showDemoDoor false means no door, so the
    // widget test above is testing a switch that really switches.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1100);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_DemoAuth(() async => _session()), showDoor: false));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('دخول تجريبي'), findsNothing);
  });

  testWidgets('the tap is acknowledged at once, then the screen says it is waiting',
      (WidgetTester tester) async {
    final Completer<AuthSession> pending = Completer<AuthSession>();
    await pumpTall(tester, _DemoAuth(() => pending.future));

    await tester.tap(find.text('دخول تجريبي'));
    await tester.pump();

    // Immediately: a spinner, and the door is no longer tappable twice.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Six seconds later the same wait has words, because the demo instance sleeps.
    await tester.pump(const Duration(seconds: 7));
    expect(find.textContaining('السيرفر بيصحّى'), findsOneWidget);

    pending.complete(_session());
    await tester.pumpAndSettle();
  });

  testWidgets('a network failure is a sentence, not silence', (WidgetTester tester) async {
    await pumpTall(tester, _DemoAuth(() async => throw const ApiException(
          failure: ApiFailure.network,
          code: 'network',
          message: 'offline',
        )));
    await tester.tap(find.text('دخول تجريبي'));
    await tester.pumpAndSettle();
    expect(find.textContaining('مش قادرين نتصل'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a demo that is switched off says so, not "wrong credentials"',
      (WidgetTester tester) async {
    await pumpTall(tester, _DemoAuth(() async => throw const ApiException(
          failure: ApiFailure.notFound,
          code: 'not_found',
          message: 'off',
        )));
    await tester.tap(find.text('دخول تجريبي'));
    await tester.pumpAndSettle();
    expect(find.text('الدخول التجريبي مش متاح على السيرفر ده'), findsOneWidget);
  });

  testWidgets('a call that never answers ends in a timeout message',
      (WidgetTester tester) async {
    // Never completes: the controller's own bound has to end it.
    final Completer<AuthSession> never = Completer<AuthSession>();
    await pumpTall(tester, _DemoAuth(() => never.future));
    await tester.tap(find.text('دخول تجريبي'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(find.textContaining('السيرفر مش رد في الوقت'), findsOneWidget);
  });

  testWidgets('a successful demo sign-in leaves the screen', (WidgetTester tester) async {
    await pumpTall(tester, _DemoAuth(() async => _session()));
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.tap(find.text('دخول تجريبي'));
    await tester.pumpAndSettle();
    final ProviderContainer container =
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(container.read(sessionProvider).isSignedIn, isTrue);
  });

  testWidgets('the door holds both its lines inside its own edge', (WidgetTester tester) async {
    // The hint «يفتح حساب تجريبي جاهز، من غير رمز» was sitting on the outlined
    // button's bottom edge: two lines of text need more room than the 52 a
    // one-line button asks for, and the stock padding gave it none.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_DemoAuth(() async => _session())));
    await tester.pumpAndSettle();

    final Rect door = tester.getRect(find.byType(OutlinedButton));
    final Rect hint = tester.getRect(find.text('يفتح حساب تجريبي جاهز، من غير رمز'));
    expect(hint.bottom, lessThanOrEqualTo(door.bottom - 8),
        reason: 'the hint sits on the door\'s bottom edge instead of inside it');
    expect(hint.top, greaterThanOrEqualTo(door.top + 4));
    expect(tester.takeException(), isNull);
  });
}
