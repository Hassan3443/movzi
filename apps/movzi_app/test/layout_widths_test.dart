import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/job_card.dart';
import 'package:movzi_app/ui/shared/settings_tile.dart';
import 'package:movzi_app/ui/driver/widgets/request_card.dart';
import 'package:movzi_app/ui/driver/wallet_screen.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The four widths and the two text scales the review asks for, on the widget
/// that appears on the most screens.
///
/// 320 is the small phone, 414 the common one, 768 a tablet and 1440 a desktop.
/// Text scale 1.6 is a reader who has turned the phone up, and it is where the
/// reference chip and the home header both overflowed tonight. A layout that
/// throws at any of these is a bug, not a preference.
void main() {
  Job move() => Job(
        id: 'job_123456',
        status: JobStatus.requested,
        createdAt: DateTime.utc(2026, 12, 15),
        total: 250,
        paymentMethod: 'cod',
        distanceKm: 9,
        vehicleCode: 'V1',
        receiverName: 'Hoda Kamel',
        shipperPhone: '+201000000051',
        driverPayout: 212,
      );

  for (final double width in <double>[320, 414, 768, 1440]) {
    for (final double scale in <double>[1.0, 1.6]) {
      testWidgets('the move card lays out at $width wide, text scale $scale', (tester) async {
        tester.view.physicalSize = Size(width * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.driver(),
            locale: const Locale('ar'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: JobCard(job: move(), arabic: true, showPayout: true),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final locale in ['ar', 'en']) {
    testWidgets('driver offer and mixed-script account at 320 px, 160% $locale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.driver(),
        locale: Locale(locale),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 900), textScaler: TextScaler.linear(1.6)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                SettingsTile(
                  icon: Icons.person_outline,
                  label: locale == 'ar' ? 'البيانات الشخصية' : 'Personal details',
                  value: 'Mahmoud Abdel-Rahman',
                  onTap: () {},
                ),
                DriverRequestCard(
                  job: move(), arabic: locale == 'ar', onAccept: () {}, onDetails: () {},
                ),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(tester.element(find.byType(DriverRequestCard)));
      final details = find.text(l.requestDetails);
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();
      expect(find.text(l.fareDetails), findsOneWidget);
      expect(find.text('Mahmoud Abdel-Rahman'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // The wallet hero is the screen whose strip overflowed at 1.6, so it gets the
  // same eight cases. The providers are stubbed with the shapes the API sends,
  // not with a real server.
  for (final double width in <double>[320, 1440]) {
    for (final double scale in <double>[1.0, 1.6]) {
      testWidgets('the wallet lays out at $width wide, text scale $scale', (tester) async {
        tester.view.physicalSize = Size(width * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({'movzi.settings.locale': 'ar'});
        await tester.pumpWidget(ProviderScope(
          overrides: <Override>[
            walletProvider.overrideWith((Ref ref) async => Wallet.fromJson(<String, Object?>{
                  'balance': 12345,
                  'pendingPayout': 300,
                  'commissionOwed': 30,
                  'entries': <Object?>[
                    <String, Object?>{'amount': 30, 'kind': 'commission', 'jobId': 'job_123456'},
                  ],
                })),
            earningsProvider.overrideWith((Ref ref) async => Earnings.fromJson(<String, Object?>{
                  'totals': <String, Object?>{'jobs': 1, 'commission': 30, 'payout': 170},
                  'jobs': <Object?>[
                    <String, Object?>{'jobId': 'job_123456', 'commission': 30, 'payout': 170},
                  ],
                })),
            zonesProvider.overrideWith((Ref ref) async => const <Zone>[]),
          ],
          child: MaterialApp(
            theme: AppTheme.driver(),
            locale: const Locale('ar'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 900),
                textScaler: TextScaler.linear(scale),
              ),
              child: const WalletScreen(),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
