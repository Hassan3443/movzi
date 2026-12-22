import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shipper/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_root.dart';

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

Job _job(String status, {bool driver = false, String id = 'job_123456'}) =>
    Job.fromJson(<String, Object?>{
      'id': id,
      'status': status,
      'createdAt': '2026-12-15T01:00:00Z',
      'pickup': {'address': '21 Nasr City St.', 'nameAr': 'مدينة نصر', 'lat': 30.06, 'lng': 31.34},
      'dropoff': {'address': '5 Baghdad St.', 'nameAr': 'مصر الجديدة', 'lat': 30.09, 'lng': 31.32},
      'pricing': {'total': 850},
      'paymentMethod': 'cod',
      if (driver)
        'driver': {'id': 'drv_1', 'name': 'سيد إبراهيم', 'phone': '01111111111', 'rating': 4.8},
    });

Widget _shell(List<Job> jobs) => ProviderScope(
      overrides: <Override>[
        jobRepositoryProvider.overrideWithValue(_Repository(jobs)),
        walletProvider.overrideWith((Ref ref) async => Wallet.fromJson(<String, Object?>{'balance': 0})),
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
        theme: AppTheme.shipper(),
        home: const ShipperHomeScreen(),
      ),
    );

Future<void> _face(String family, List<String> files) async {
  final FontLoader loader = FontLoader(family);
  for (final String f in files) {
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

const bool _compareGoldens = bool.fromEnvironment('GOLDENS');

/// The shipper home at 1440, in the two states the audit's page 5 is about: a
/// search (request beside the history, no stretched map) and an assigned move
/// (map on top, trip data under it, the action as wide as its column). Regenerate
/// with `flutter test --dart-define=GOLDENS=true --update-goldens test/wide_home_test.dart`.
void main() {
  setUpAll(() async {
    await _face('Noto Sans Arabic', <String>[
      'assets/fonts/NotoSansArabic-Regular.ttf',
      'assets/fonts/NotoSansArabic-Medium.ttf',
      'assets/fonts/NotoSansArabic-SemiBold.ttf',
      'assets/fonts/NotoSansArabic-Bold.ttf',
    ]);
    await _face('Tajawal', <String>[
      'assets/fonts/Tajawal-Regular.ttf',
      'assets/fonts/Tajawal-Bold.ttf',
    ]);
    await _face('MaterialIcons', <String>[
      '${resolveFlutterRoot()}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('wide searching', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(_shell(<Job>[
      _job('requested'),
      _job('completed', id: 'job_999001'),
    ]));
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {}
    if (_compareGoldens) {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/wide/home_1440_searching.png'));
    }
  });

  testWidgets('wide assigned', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(_shell(<Job>[
      _job('assigned', driver: true),
      _job('completed', id: 'job_999001'),
    ]));
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {}
    if (_compareGoldens) {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens/wide/home_1440_assigned.png'));
    }
  });
}
