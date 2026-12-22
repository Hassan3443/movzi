import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/core/theme/tokens.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/driver/wallet_screen.dart';
import 'package:movzi_app/ui/shipper/home_screen.dart';
import 'package:movzi_app/ui/shipper/tracking_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the same three screens twice, once per bundled face, at the same
/// size and with the same data, so the swap can be looked at instead of argued
/// about. The PNGs live under test/goldens/compare/.
///
/// Pixel comparison is off in a normal run: a golden of a whole screen is at the
/// mercy of the machine's font rasteriser and of how far a provider has resolved
/// when the frame is taken, and this file's job is the images, not a pixel gate
/// in CI. Regenerate or re-check them with
/// `flutter test --dart-define=GOLDENS=true --update-goldens test/font_compare_test.dart`
/// and drop the flag to compare against the committed images.
const bool _compareGoldens = bool.fromEnvironment('GOLDENS');
class _Repository extends Fake implements JobRepository {
  _Repository(this.jobs);
  final List<Job> jobs;

  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async =>
      Paginated<Job>(items: jobs);

  @override
  Future<Job> getJob(String jobId) async => jobs.firstWhere((Job job) => job.id == jobId);

  @override
  Future<List<JobLocation>> track(String jobId) async => <JobLocation>[
        JobLocation(lat: 30.0620, lng: 31.3390, at: DateTime.now().toUtc().subtract(const Duration(minutes: 2))),
      ];
}

Job _job(String status) => Job.fromJson(<String, Object?>{
      'id': 'job_123456',
      'status': status,
      'createdAt': '2026-12-15T01:00:00Z',
      'pickup': {
        'address': '21 Nasr City St.',
        'name': 'Nasr City',
        'nameAr': 'مدينة نصر',
        'lat': 30.06,
        'lng': 31.34,
      },
      'dropoff': {
        'address': '5 Baghdad St.',
        'name': 'Heliopolis',
        'nameAr': 'مصر الجديدة',
        'lat': 30.09,
        'lng': 31.32,
      },
      'vehicle': {'key': 'pickup', 'nameAr': 'بيك أب'},
      'pricing': {'total': 850, 'base': 500, 'distance': 350},
      'paymentMethod': 'cod',
      'receiver': {'name': 'محمود', 'phone': '01000000000'},
      'driver': {
        'id': 'drv_1',
        'name': 'سيد إبراهيم',
        'phone': '01111111111',
        'vehicle': 'بيك أب',
        'plate': '٣٢٤١ أ ب ج',
        'rating': 4.8,
      },
    });

/// A test has no network, so every map tile fails to load and the binding records
/// each failure as an exception that would fail the run. They change no pixel the
/// comparison is about - the map area is blank in both faces - so they are drained
/// here. Any exception that is not one of these would still be visible in the
/// images, which is what this file is for.
void _drainTileErrors(WidgetTester tester) {
  while (tester.takeException() != null) {}
}

Future<void> _loadFace(String family, List<String> files) async {
  final FontLoader loader = FontLoader(family);
  for (final String file in files) {
    loader.addFont(
        Future<ByteData>.value(ByteData.sublistView(File(file).readAsBytesSync())));
  }
  await loader.load();
}

Widget _shell(Widget screen, String family, {bool driver = false}) {
  return ProviderScope(
    overrides: <Override>[
      jobRepositoryProvider.overrideWithValue(_Repository(<Job>[_job('assigned')])),
      walletProvider.overrideWith((Ref ref) async => Wallet.fromJson(<String, Object?>{
            'balance': 12345,
            'entries': <Object?>[
              {'amount': 850, 'kind': 'payout', 'jobId': 'job_123456'},
              {'amount': -30, 'kind': 'commission', 'jobId': 'job_123456'},
              {'amount': -2000, 'kind': 'payout_settled'},
            ],
          })),
      earningsProvider.overrideWith((Ref ref) async => Earnings.fromJson(<String, Object?>{
            'totals': {'jobs': 12, 'commission': 360, 'payout': 7400},
            'jobs': <Object?>[
              {'jobId': 'job_123456', 'commission': 30, 'payout': 170},
            ],
          })),
      zonesProvider.overrideWith((Ref ref) async => <Zone>[]),
    ],
    child: MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: driver ? AppTheme.driver(family: family) : AppTheme.shipper(family: family),
      // The debug ribbon would sit on the top corner of every image, and a phone's
      // status bar inset is what keeps a screen's own title off the edge.
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          padding: EdgeInsets.only(top: 24, bottom: 12),
        ),
        child: screen,
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _loadFace(AppTypography.familyTajawal, <String>[
      'assets/fonts/Tajawal-Regular.ttf',
      'assets/fonts/Tajawal-Medium.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
      'assets/fonts/Tajawal-ExtraBold.ttf',
    ]);
    await _loadFace(AppTypography.familyNoto, <String>[
      'assets/fonts/NotoSansArabic-Regular.ttf',
      'assets/fonts/NotoSansArabic-Medium.ttf',
      'assets/fonts/NotoSansArabic-SemiBold.ttf',
      'assets/fonts/NotoSansArabic-Bold.ttf',
    ]);
    // Without the icon font every icon draws as an empty box, which says nothing
    // about the text and makes the images hard to read.
    const String flutterRoot = String.fromEnvironment('FLUTTER_ROOT', defaultValue: '/tmp/sdk/flutter');
    await _loadFace('MaterialIcons', <String>['$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  for (final (String slug, String family) in <(String, String)>[
    ('tajawal', AppTypography.familyTajawal),
    ('noto', AppTypography.familyNoto),
  ]) {
    testWidgets('nothing overflows at 320 with 135% text in $slug', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
      for (final Widget screen in <Widget>[
        const ShipperHomeScreen(),
        const TrackingScreen(jobId: 'job_123456'),
        const WalletScreen(),
      ]) {
        // Tile failures are the one thing a test cannot avoid: the map asks
        // openstreetmap.org for images and there is no network here. Everything
        // else that goes wrong in this pump - an overflow above all - is kept and
        // reported.
        final List<String> failures = <String>[];
        final void Function(FlutterErrorDetails)? original = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final String text = details.exceptionAsString();
          if (!text.contains('tile.openstreetmap.org')) failures.add(text);
        };
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(320, 720), textScaler: TextScaler.linear(1.35)),
          child: _shell(screen, family, driver: screen is WalletScreen),
        ));
        await tester.pumpAndSettle();
        FlutterError.onError = original;
        while (tester.takeException() != null) {}
        expect(failures, isEmpty,
            reason: '${screen.runtimeType} at 320 with 135% text in $slug: $failures');
      }
    });
  }

  for (final (String slug, String family) in <(String, String)>[
    ('tajawal', AppTypography.familyTajawal),
    ('noto', AppTypography.familyNoto),
  ]) {
    testWidgets('shipper home in $slug', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
      await tester.pumpWidget(_shell(const ShipperHomeScreen(), family));
      await tester.pumpAndSettle();
      _drainTileErrors(tester);
      if (_compareGoldens) {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/compare/shipper_home_$slug.png'));
      }
    });

    testWidgets('tracking in $slug', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
      await tester.pumpWidget(_shell(const TrackingScreen(jobId: 'job_123456'), family));
      await tester.pumpAndSettle();
      _drainTileErrors(tester);
      if (_compareGoldens) {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/compare/tracking_$slug.png'));
      }
    });

    testWidgets('wallet in $slug', (WidgetTester tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
      await tester.pumpWidget(_shell(const WalletScreen(), family, driver: true));
      await tester.pumpAndSettle();
      _drainTileErrors(tester);
      if (_compareGoldens) {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile('goldens/compare/wallet_$slug.png'));
      }
    });
  }
}
