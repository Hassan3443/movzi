import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/formatting/money_format.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/requests.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/driver/wallet_screen.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:movzi_app/ui/shipper/home_screen.dart';
import 'package:movzi_app/ui/shipper/tracking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Audit page 12: 320 wide at 200% text, error messages a screen reader can
/// announce, and a price read as one value rather than a number and a currency.
class _Repository extends Fake implements JobRepository {
  _Repository(this.jobs);
  final List<Job> jobs;

  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async =>
      Paginated<Job>(items: jobs);

  @override
  Future<Job> getJob(String jobId) async => jobs.first;

  @override
  Future<List<JobLocation>> track(String jobId) async => const <JobLocation>[];
}

Job _job() => Job.fromJson(<String, Object?>{
      'id': 'job_123456',
      'status': 'assigned',
      'createdAt': '2026-12-15T01:00:00Z',
      'pickup': {'address': '21 Nasr City St.', 'nameAr': 'مدينة نصر'},
      'dropoff': {'address': '5 Baghdad St.', 'nameAr': 'مصر الجديدة'},
      'pricing': {'total': 850},
      'paymentMethod': 'cod',
      'driver': {'id': 'drv_1', 'name': 'سيد إبراهيم', 'phone': '01111111111', 'rating': 4.8},
    });

Widget _shell(Widget screen, {bool driver = false}) => ProviderScope(
      overrides: <Override>[
        jobRepositoryProvider.overrideWithValue(_Repository(<Job>[_job()])),
        walletProvider.overrideWith((Ref ref) async => Wallet.fromJson(<String, Object?>{
              'balance': 12345,
              'entries': <Object?>[
                {'amount': 850, 'kind': 'payout', 'jobId': 'job_123456'},
              ],
            })),
        earningsProvider.overrideWith((Ref ref) async => Earnings.fromJson(<String, Object?>{
              'totals': {'jobs': 1, 'commission': 30, 'payout': 170},
              'jobs': <Object?>[
                {'jobId': 'job_123456', 'commission': 30, 'payout': 170},
              ],
            })),
        zonesProvider.overrideWith((Ref ref) async => <Zone>[]),
      ],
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
        theme: driver ? AppTheme.driver() : AppTheme.shipper(),
        home: screen,
      ),
    );

void main() {
  testWidgets('nothing overflows at 320 wide with 200% text', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});

    for (final (String name, Widget screen, bool driver) in <(String, Widget, bool)>[
      ('login', const LoginScreen(), false),
      ('home', const ShipperHomeScreen(), false),
      ('tracking', const TrackingScreen(jobId: 'job_123456'), false),
      ('wallet', const WalletScreen(), true),
    ]) {
      final List<String> failures = <String>[];
      final void Function(FlutterErrorDetails)? original = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        final String text = details.exceptionAsString();
        // Map tiles cannot load in a test; that is the one expected failure.
        if (!text.contains('tile.openstreetmap.org')) failures.add(text);
      };
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(2)),
        child: _shell(screen, driver: driver),
      ));
      await tester.pumpAndSettle();
      FlutterError.onError = original;
      while (tester.takeException() != null) {}
      expect(failures, isEmpty, reason: '$name at 320 / 200%: $failures');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test('a price is spoken as one value', () {
    expect(MoneyFormat.spoken(850, arabic: true), '850 جنيه مصري');
    expect(MoneyFormat.spoken(850, arabic: false), '850 Egyptian pounds');
  });

  test('the request result knows whether anything was sent', () {
    OtpRequestResult result(String delivery) => OtpRequestResult.fromJson(<String, Object?>{
          'requestId': 'otp_1',
          'expiresAt': '2026-12-15T01:05:00Z',
          'delivery': delivery,
        });
    expect(result('none').sent, isFalse);
    expect(result('sms').sent, isTrue);
    // An older server that does not say is not evidence that a text arrived.
    expect(
        OtpRequestResult.fromJson(<String, Object?>{'requestId': 'otp_2'}).sent, isFalse);
  });
}
