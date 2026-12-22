import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/formatting/phone_format.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/auth/auth_actions.dart';
import 'package:movzi_app/ui/auth/auth_fields.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The December 19 redesign: the phone field, the code boxes, the button states
/// and the resend wait, tested where they can be tested without a server.
Widget _app(Widget child, {Locale locale = const Locale('ar')}) => ProviderScope(
      child: MaterialApp(
        locale: locale,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.shipper(),
        home: Scaffold(body: child),
      ),
    );

void main() {
  group('Egyptian phone numbers', () {
    test('every way an Egyptian mobile is written becomes one number', () {
      for (final String input in <String>[
        '01012345678',
        '1012345678',
        '+201012345678',
        '00201012345678',
        '0101 234 5678',
        '٠١٠١٢٣٤٥٦٧٨', // Arabic-Indic digits from an Arabic keyboard
      ]) {
        expect(PhoneFormat.e164(input), '+201012345678', reason: input);
      }
    });

    test('a landline or a short number is not an Egyptian mobile', () {
      expect(PhoneFormat.e164('0223456789'), isNull);
      expect(PhoneFormat.e164('0101234'), isNull);
      expect(PhoneFormat.e164(''), isNull);
    });

    test('the number is shown grouped, and the pretty form keeps +20', () {
      expect(PhoneFormat.group('01012345678'), '010 1234 5678');
      expect(PhoneFormat.pretty('01012345678'), '+20 10 1234 5678');
    });
  });

  testWidgets('the continue button stays disabled until the number is valid',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(_app(const LoginScreen()));
    await tester.pumpAndSettle();

    final Finder button = find.byType(AuthPrimaryButton);
    expect(button, findsOneWidget);
    AuthPrimaryButton widget = tester.widget<AuthPrimaryButton>(button);
    expect(widget.onPressed, isNull, reason: 'empty field: nothing to continue with');

    await tester.enterText(find.byType(TextField).first, '0101');
    await tester.pumpAndSettle();
    widget = tester.widget<AuthPrimaryButton>(button);
    expect(widget.onPressed, isNull, reason: 'a partial number is not a number');

    await tester.enterText(find.byType(TextField).first, '01012345678');
    await tester.pumpAndSettle();
    widget = tester.widget<AuthPrimaryButton>(button);
    expect(widget.onPressed, isNotNull, reason: 'a valid Egyptian mobile enables the action');
  });

  testWidgets('the code boxes follow the length the server asked for',
      (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final int length in <int>[4, 6]) {
      await tester.pumpWidget(_app(SizedBox(
        width: 360,
        child: OtpInputField(controller: controller, length: length, onCompleted: () {}),
      )));
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedContainer), findsNWidgets(length));
    }
  });

  testWidgets('pasting a whole code fills every box and verifies once',
      (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);
    int completions = 0;
    await tester.pumpWidget(_app(SizedBox(
      width: 360,
      child: OtpInputField(
        controller: controller,
        length: 6,
        onCompleted: () => completions++,
      ),
    )));
    await tester.pumpAndSettle();

    // A paste arrives as one text change on the single field underneath.
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();

    expect(controller.text, '123456');
    expect(completions, 1, reason: 'the sixth digit completes the code exactly once');
    expect(find.text('1'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
  });

  testWidgets('a code longer than the boxes is cut to their length',
      (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(SizedBox(
      width: 360,
      child: OtpInputField(controller: controller, length: 6, onCompleted: () {}),
    )));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456789');
    await tester.pumpAndSettle();
    expect(controller.text.length, 6);
  });

  testWidgets('the resend wait is a countdown, then an action',
      (WidgetTester tester) async {
    DateTime now = DateTime(2026, 12, 19, 12);
    await tester.pumpWidget(_app(SizedBox(
      width: 360,
      child: ResendCodeTimer(seconds: 2, onResend: () async {}, clock: () => now),
    )));
    await tester.pump();
    expect(find.textContaining('00:0'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);

    now = now.add(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(TextButton), findsOneWidget);
  });

  testWidgets('the login screen speaks Arabic and switches to English',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(_app(const LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('أهلاً بيك في موڤزي'), findsOneWidget);
    expect(find.text('متابعة'), findsOneWidget);
    // The switch offers the other language by name.
    expect(find.text('EN'), findsOneWidget);
  });

  testWidgets('the driver build says what a driver is here for',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(_app(const LoginScreen(isDriver: true)));
    await tester.pumpAndSettle();
    expect(find.text('استقبل طلبات نقل وابدأ شغلك مع موڤزي'), findsWidgets);
  });
}
