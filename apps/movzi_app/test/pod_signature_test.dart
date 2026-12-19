import 'package:movzi_app/core/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/driver/pod_screen.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';
import 'package:movzi_app/ui/shared/signature_pad.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The signature step is the only place the receiver writes on the screen, and
/// the submit button is dark until he does. That gate was never seen working:
/// the harness cannot type into the 4-digit field, so the step could not be
/// reached in a browser. Here the flow is driven the way the driver drives it -
/// code, waiver, stroke - and the stroke is a real drag across the pad.
class _Repository extends Fake implements JobRepository {
  _Repository(this.job);
  final Job job;

  @override
  Future<Job> getJob(String jobId) async => job;

  @override
  Future<bool> verifyPodOtp(String jobId, String code) async => true;

  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async =>
      Paginated(items: <Job>[job]);
}

Job _job() => Job.fromJson(<String, Object?>{
      'id': 'job_seed_14',
      'status': 'at_dropoff',
      'createdAt': '2026-12-15T01:00:00Z',
      'pickup': <String, Object?>{'address': '21 Nasr City St.'},
      'dropoff': <String, Object?>{'address': '8 Makram Ebeid St.', 'zoneId': 'zn_nasr_city'},
      'receiver': <String, Object?>{'name': 'Hoda Kamel', 'phone': '+201000000099'},
      'pricing': <String, Object?>{'total': 388, 'paymentMethod': 'cod'},
      'podOtp': '4718',
    });

Future<void> _pump(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(414, 896);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
  final Job job = _job();
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      jobRepositoryProvider.overrideWithValue(_Repository(job)),
      zonesProvider.overrideWith((Ref ref) async => const <Zone>[]),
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
      home: PodScreen(jobId: job.id),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a stroke on the pad is what lets the receiver sign off',
      (WidgetTester tester) async {
    await _pump(tester);
    final AppLocalizations l =
        AppLocalizations.of(tester.element(find.byType(PodScreen)));

    // Step 1: the receiver's code.
    await tester.enterText(find.byType(TextField), '4718');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryActionButton, l.podOtpVerify));
    await tester.pumpAndSettle();

    // Step 2: no camera here, so the driver records that the photos were waived.
    await tester.tap(find.text(l.podWaivePhotos));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.podWaiveConfirm));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryActionButton, l.continueLabel));
    await tester.pumpAndSettle();

    // Step 3: the pad, empty. The submit is dark and says why.
    expect(find.byType(SignaturePad), findsOneWidget);
    expect(find.text(l.podSignFirst), findsOneWidget);
    PrimaryActionButton submit() => tester.widget<PrimaryActionButton>(
        find.widgetWithText(PrimaryActionButton, l.podSubmit));
    expect(submit().onPressed, isNull);

    // A tap is not a signature: the receiver's finger has to move.
    await tester.tap(find.byType(SignaturePad));
    await tester.pumpAndSettle();
    expect(submit().onPressed, isNull);

    // The stroke itself, as a finger makes it.
    final Offset pad = tester.getCenter(find.byType(SignaturePad));
    final TestGesture pen = await tester.startGesture(pad + const Offset(-80, -10));
    for (int i = 1; i <= 8; i++) {
      await pen.moveBy(Offset(20, i.isEven ? 12 : -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pen.up();
    await tester.pumpAndSettle();

    // The stroke reached the controller, so the button is live and the "sign
    // first" line is gone.
    expect(submit().onPressed, isNotNull);
    expect(find.text(l.podSignFirst), findsNothing);
    expect(find.text(l.podAgreement('Hoda Kamel')), findsOneWidget);
    // Cash on delivery says what changes hands, above the pad.
    expect(find.textContaining('388'), findsWidgets);

    // And clearing it takes the button back to dark: the gate is the ink, not
    // the step the driver happens to be on.
    await tester.tap(find.text(l.podSignatureClear));
    await tester.pumpAndSettle();
    expect(submit().onPressed, isNull);
    expect(find.text(l.podSignFirst), findsOneWidget);
  });
}
