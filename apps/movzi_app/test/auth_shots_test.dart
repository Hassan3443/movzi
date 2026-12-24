import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_root.dart';

/// Real renders of the redesigned sign-in and code screens, for the deliverable
/// PDF. Every image in test/goldens/auth is this app drawn by the test renderer
/// with the real fonts loaded - none of them are mockups.
class _FakeAuth extends Fake implements AuthRepository {
  _FakeAuth({this.verifyError});

  final Object? verifyError;

  @override
  Future<OtpRequestResult> requestOtp(String phone) async => OtpRequestResult(
        requestId: 'otp_screenshot',
        expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 5)),
        codeLength: 6,
        delivery: 'none',
      );

  @override
  Future<AuthSession> verifyOtp({
    required String requestId,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    if (verifyError != null) {
      throw verifyError!;
    }
    return AuthSession(
      token: 'token',
      user: User.fromJson(<String, Object?>{
        'id': 'usr_1',
        'name': 'حسن',
        'phone': '+201012345678',
        'role': 'shipper',
      }),
    );
  }
}

/// A repository that never answers, so the waiting states can be photographed.
class _SlowAuth extends Fake implements AuthRepository {
  @override
  Future<OtpRequestResult> requestOtp(String phone) => Completer<OtpRequestResult>().future;

  @override
  Future<AuthSession> demoSession(String phone) => Completer<AuthSession>().future;
}

Future<void> _faces() async {
  Future<void> load(String family, List<String> files) async {
    final FontLoader loader = FontLoader(family);
    for (final String f in files) {
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Noto Sans Arabic', <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-Medium.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]);
  await load('Tajawal', <String>[
    'assets/fonts/Tajawal-Regular.ttf',
    'assets/fonts/Tajawal-Medium.ttf',
    'assets/fonts/Tajawal-Bold.ttf',
    'assets/fonts/Tajawal-ExtraBold.ttf',
  ]);
  await load('MaterialIcons', <String>[
    '${resolveFlutterRoot()}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required String locale,
  bool keyboard = false,
  Object? verifyError,
  double textScale = 1,
  AuthRepository? auth,
}) async {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.viewInsets = keyboard
      ? FakeViewPadding(bottom: (size.height * 0.42) * 2)
      : FakeViewPadding.zero;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': locale});
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      authRepositoryProvider.overrideWithValue(auth ?? _FakeAuth(verifyError: verifyError)),
    ],
    child: MediaQuery(
      data: MediaQueryData.fromView(tester.view).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: const MovziApp(),
    ),
  ));
  await tester.pumpAndSettle();
  await _brand(tester, find.byType(MovziApp));
  expect(tester.takeException(), isNull);
}

/// The header mark is an asset image, and the renderer captures whatever has
/// been decoded by the time it is asked. Without this the mark is painted in
/// some frames and missing in others, which is exactly what the first set of
/// renders showed: present at 320 and 1440, absent at 390.
Future<void> _brand(WidgetTester tester, Finder host) async {
  await tester.runAsync(() async {
    for (final String f in <String>['assets/brand/mark_dark.png', 'assets/brand/mark.png']) {
      await precacheImage(AssetImage(f), tester.element(host));
    }
  });
  await tester.pumpAndSettle();
}

Future<void> _toCodeStep(WidgetTester tester, String phone) async {
  await tester.enterText(find.byType(TextField).first, phone);
  await tester.pumpAndSettle();
  await tester.tap(find.text('ابعت كود التحقق').last);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  // These renders are the release shape of the app - no dev-only demo door - and
  // they are the images in the deliverable PDF. A MOVZI_DEV build adds the door
  // and moves the page, so the shots are not run in that mode; the demo door has
  // its own file, and that one requires the flag.
  if (Env.isDev) {
    return;
  }
  setUpAll(_faces);

  testWidgets('phone step - Arabic, phone size', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/01_login_ar_390.png'));
  });

  testWidgets('phone step - English, phone size', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'en');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/02_login_en_390.png'));
  });

  testWidgets('phone step - Arabic, small phone', (WidgetTester tester) async {
    await _pump(tester, size: const Size(320, 568), locale: 'ar');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/03_login_ar_320.png'));
  });

  testWidgets('phone step - Arabic, keyboard up', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar', keyboard: true);
    final field = find.byType(TextField).first;
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(844 * 0.58));
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/04_login_ar_keyboard.png'));
  });

  testWidgets('phone step - invalid number error', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar');
    await tester.enterText(find.byType(TextField).first, '0101');
    await tester.pumpAndSettle();
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/05_login_ar_error.png'));
  });

  testWidgets('phone step - 200% text', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar', textScale: 2);
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/06_login_ar_text200.png'));
    await tester.enterText(find.byType(TextField).first, '01012345678');
    await tester.pumpAndSettle();
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/06b_login_ar_text200_filled.png'));
  });

  testWidgets('code step - Arabic', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar');
    await _toCodeStep(tester, '01012345678');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/07_code_ar_390.png'));
  });

  testWidgets('code step - English', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'en');
    await tester.enterText(find.byType(TextField).first, '01012345678');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send the code').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/08_code_en_390.png'));
  });

  testWidgets('code step - wrong code', (WidgetTester tester) async {
    await _pump(
      tester,
      size: const Size(390, 844),
      locale: 'ar',
      verifyError: const ApiException(
        failure: ApiFailure.unauthorized,
        code: 'invalid_code',
        message: 'wrong',
      ),
    );
    await _toCodeStep(tester, '01012345678');
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Codes keep their numeric order even in an RTL interface.
    final digits = '123456'.split('').map((digit) =>
        tester.getCenter(find.byKey(ValueKey<String>(digit))).dx).toList();
    for (int i = 1; i < digits.length; i++) {
      expect(digits[i], greaterThan(digits[i - 1]));
    }
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/09_code_ar_error.png'));
  });

  testWidgets('phone step - tablet 768', (WidgetTester tester) async {
    await _pump(tester, size: const Size(768, 1024), locale: 'ar');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/10_login_ar_768.png'));
  });

  testWidgets('phone step - desktop 1440', (WidgetTester tester) async {
    await _pump(tester, size: const Size(1440, 900), locale: 'ar');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/11_login_ar_1440.png'));
  });

  testWidgets('phone step - desktop 1440 English', (WidgetTester tester) async {
    await _pump(tester, size: const Size(1440, 900), locale: 'en');
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/12_login_en_1440.png'));
  });

  testWidgets('phone step - sending the code', (WidgetTester tester) async {
    await _pump(tester, size: const Size(390, 844), locale: 'ar', auth: _SlowAuth());
    await tester.enterText(find.byType(TextField).first, '01012345678');
    await tester.pump();
    await tester.tap(find.text('ابعت كود التحقق').last);
    await tester.pump();
    await expectLater(find.byType(MovziApp),
        matchesGoldenFile('goldens/auth/13_login_ar_sending.png'));
  });

  testWidgets('demo door - waking the server', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(420, 980) * 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[authRepositoryProvider.overrideWithValue(_SlowAuth())],
      child: MaterialApp(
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
        home: const Scaffold(body: LoginScreen(showDemoDoor: true)),
      ),
    ));
    await tester.pumpAndSettle();
    await _brand(tester, find.byType(MaterialApp));
    await tester.tap(find.text('دخول تجريبي'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/auth/14_demo_ar_waking.png'));
    // Let the bounded wait expire, so the test ends with no pending timer.
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
  });
}
