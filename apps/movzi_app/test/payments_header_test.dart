import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/jobs_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/core/theme/tokens.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shipper/payment_summary_card.dart';
import 'package:movzi_app/ui/shipper/payments_screen.dart';
import 'package:movzi_app/ui/shared/date_filter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The period filter on My Payments.
///
/// It sat at the far end of the heading row, a bare icon square on the page under
/// the summary card's rounded corner: nothing on the screen said it filtered the
/// list below it, and the icon inside it was laid out from the start of its box
/// instead of the middle. These tests hold both shut.
class _Repository extends Fake implements JobRepository {
  _Repository(this.jobs);
  final List<Job> jobs;

  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async =>
      Paginated(items: jobs);
}

Job _completed(String id, int total) => Job.fromJson(<String, Object?>{
      'id': id,
      'status': 'completed',
      'createdAt': '2026-12-10T09:00:00Z',
      'deliveredAt': '2026-12-10T11:00:00Z',
      'pickup': <String, Object?>{
        'address': '21 Nasr City St.',
        'name': 'Nasr City',
        'nameAr': 'مدينة نصر',
        'lat': 30.06,
        'lng': 31.34,
      },
      'dropoff': <String, Object?>{
        'address': '5 Baghdad St.',
        'name': 'Heliopolis',
        'nameAr': 'مصر الجديدة',
        'lat': 30.09,
        'lng': 31.32,
      },
      'pricing': <String, Object?>{'total': total},
      'driverPayout': (total * 0.8).round(),
      'driverId': 'usr_drv_mahmoud',
      'driver': <String, Object?>{'name': 'Mahmoud Abdel-Rahman', 'phone': '+201000000020'},
    });

Future<AppLocalizations> _open(WidgetTester tester,
    {Size size = const Size(360, 780), double scale = 1.0}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
  final List<Job> jobs = <Job>[
    _completed('job_aaaaaaaa', 327),
    _completed('job_bbbbbbbb', 428),
  ];
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      jobRepositoryProvider.overrideWithValue(_Repository(jobs)),
    ],
  );
  addTearDown(container.dispose);
  // The screen draws what the controller holds; in the app the shell loads it.
  await container.read(shipperJobsProvider.notifier).refresh();
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: PaymentsScreen(onBook: () {}),
        ),
      ),
    ),
  ));
  // The list shows a shimmering skeleton while it loads, and that animation
  // never settles - so the page is pumped until the header is there instead.
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byType(DateFilterButton).evaluate().isNotEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 300));
  return AppLocalizations.of(tester.element(find.byType(PaymentsScreen)));
}

void main() {
  setUpAll(() async {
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
  });

  testWidgets('the period filter sits with the heading it filters', (WidgetTester tester) async {
    final AppLocalizations l = await _open(tester);

    final Rect heading = tester.getRect(find.text(l.paymentHistory));
    final Rect filter = tester.getRect(find.byType(DateFilterButton));
    final Rect card = tester.getRect(find.byType(PaymentSummaryCard));

    // Beside the heading, on the heading's line, not across the screen from it.
    expect(filter.center.dy, closeTo(heading.center.dy, 8));
    expect((heading.left - filter.right).abs(), lessThanOrEqualTo(AppSpacing.sm + 1),
        reason: 'the filter belongs against the heading, not at the far edge of the row');

    // And clear of the summary card, rather than sitting on its corner.
    expect(card.overlaps(filter), isFalse);
    expect(filter.top, greaterThan(card.bottom));
  });

  testWidgets('the icon is centred in its own box', (WidgetTester tester) async {
    final AppLocalizations l = await _open(tester);
    expect(find.text(l.paymentHistory), findsOneWidget);

    final Finder box = find.descendant(
      of: find.byType(DateFilterButton),
      matching: find.byType(Container),
    );
    final Rect boxRect = tester.getRect(box.first);
    final Rect icon = tester.getRect(find.descendant(
      of: find.byType(DateFilterButton),
      matching: find.byIcon(Icons.calendar_today_rounded),
    ));
    expect(icon.center.dx, closeTo(boxRect.center.dx, 0.5));
    expect(icon.center.dy, closeTo(boxRect.center.dy, 0.5));
  });

  testWidgets('it still opens the period picker', (WidgetTester tester) async {
    final AppLocalizations l = await _open(tester);
    await tester.tap(find.byType(DateFilterButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l.dateFilterTitle), findsOneWidget);
    expect(find.text(l.dateFilterApply), findsOneWidget);
  });

  testWidgets('with the text scaled up nothing overflows the header row',
      (WidgetTester tester) async {
    await _open(tester, size: const Size(320, 780), scale: 2.0);
    expect(tester.takeException(), isNull);
  });
}
