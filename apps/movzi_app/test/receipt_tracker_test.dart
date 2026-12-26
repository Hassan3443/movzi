import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/material.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/section_card.dart';
import 'package:movzi_app/ui/shared/stage_tracker.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('Noto Sans Arabic');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'));
    }
    await font.load();
  });

  Future<void> showTracker(
    WidgetTester tester,
    JobStatus status, {
    bool confirmed = false,
    bool driver = false,
    double width = 390,
    double scale = 1,
    String lang = 'ar',
  }) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: driver ? AppTheme.driver() : AppTheme.shipper(),
      locale: Locale(lang),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Match the delegates supported by the app's minimum Flutter SDK.
        // ignore: deprecated_member_use
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
          body: Builder(
              builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: SectionCard(
                          child: JobStageTracker(
                              status: status, receiptConfirmed: confirmed, asDriver: driver),
                        )),
                  ))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('delivery and desk closure do not imply customer receipt', (tester) async {
    await showTracker(tester, JobStatus.delivered, driver: true);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));
    expect(find.text('مستنيين العميل يأكد الاستلام.'), findsOneWidget);
    await showTracker(tester, JobStatus.delivered);
    expect(find.text('في انتظار تأكيد الاستلام'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));
    await showTracker(tester, JobStatus.completed);
    expect(find.text('النقلة اتقفلت من غير تأكيد العميل'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));
    await showTracker(tester, JobStatus.completed, confirmed: true);
    expect(find.text('تم تأكيد الاستلام'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(5));
  });

  testWidgets('the tracker does not repeat the header or mark arrival as delivery', (tester) async {
    await showTracker(tester, JobStatus.loaded);
    expect(find.text('التحميل'), findsOneWidget);
    expect(find.text('تم التحميل'), findsNothing);
    await showTracker(tester, JobStatus.atDropoff);
    expect(find.text('السواق وصل لمكان التسليم'), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.text('تم التسليم'), findsNothing);
  });

  test('cached job retains the time of receipt', () {
    final job = Job.fromJson(
        {'id': 'test', 'status': 'completed', 'shipperConfirmedAt': '2026-12-22T09:00:00Z'});
    expect(Job.fromJson(job.toJson()).shipperConfirmedAt, DateTime.utc(2026, 12, 22, 9));
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('all five labels fit in $lang at mobile widths and large text', (tester) async {
      for (final width in [320.0, 360.0, 375.0, 390.0, 414.0]) {
        for (final scale in [1.0, 1.6, 2.0]) {
          await showTracker(tester, JobStatus.completed,
              confirmed: true, width: width, scale: scale, lang: lang);
          final checks = find.byIcon(Icons.check_rounded);
          expect(checks, findsNWidgets(5));
          final first = tester.getCenter(checks.first);
          final last = tester.getCenter(checks.last);
          if (scale >= 1.6) expect(last.dy, greaterThan(first.dy));
          if (scale == 1 && width >= 375) expect(last.dy, first.dy);
          final labels = tester.renderObjectList<RenderParagraph>(
              find.descendant(of: find.byType(JobStageTracker), matching: find.byType(RichText)));
          expect(labels.where((p) => p.didExceedMaxLines), isEmpty);
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
