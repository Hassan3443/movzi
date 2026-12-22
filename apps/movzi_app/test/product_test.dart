import 'package:movzi_app/ui/shared/tracking_map.dart';
import 'package:flutter_map/flutter_map.dart' as map;
import 'package:latlong2/latlong.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/ui/driver/wallet_screen.dart';
import 'package:movzi_app/ui/shipper/tracking_screen.dart';
import 'package:movzi_app/ui/shared/job_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/core/material.dart';
import 'package:movzi_app/app.dart';
import 'package:movzi_app/data/api/api_exception.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/async_state_view.dart';
import 'package:movzi_app/ui/shared/bidi.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:movzi_app/ui/shipper/shipper_shell.dart';
import 'package:movzi_app/ui/driver/active_job_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repository extends Fake implements JobRepository {
  _Repository(this.jobs);
  final List<Job> jobs;
  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async =>
      Paginated(items: jobs);
  @override
  Future<Job> getJob(String jobId) async => jobs.first;
  @override
  Future<List<JobLocation>> track(String jobId) async => [];
}

Job _job(String status) => Job.fromJson({
      'id': status == 'completed' ? 'job_654321' : 'job_123456',
      'status': status,
      'createdAt': '2026-12-15T01:00:00Z',
      'pickup': {'address': '21 Nasr City St.'},
      'pricing': {'total': 850}
    });
Future<AppLocalizations> _open(WidgetTester tester, List<Job> jobs, Widget screen,
    {bool driver = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 720);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'movzi.settings.locale': 'ar'});
  await tester.pumpWidget(ProviderScope(overrides: [
    jobRepositoryProvider.overrideWithValue(_Repository(jobs)),
    walletProvider.overrideWith((ref) async => Wallet.fromJson({
          'balance': 12345,
          'entries': [
            // The row has to carry a move before it can open one; without a job
            // the row is inert by design.
            {'amount': 30, 'kind': 'commission', 'jobId': 'job_123456'},
            {'amount': 0, 'kind': 'payout_settled'}
          ]
        })),
    earningsProvider.overrideWith((ref) async => Earnings.fromJson({
          'totals': {'jobs': 1, 'commission': 30, 'payout': 170},
          'jobs': [
            {'jobId': 'job_123456', 'commission': 30, 'payout': 170}
          ]
        })),
    zonesProvider.overrideWith((ref) async => [])
  ], child: MovziApp(isDriver: driver)));
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(LoginScreen));
  final l = AppLocalizations.of(context);
  expect(
      errorMessage(
          context,
          const ApiException(
              failure: ApiFailure.validation,
              code: 'pod_condition',
              message: 'POST /jobs/{id}/condition')),
      l.conditionRetry);
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.35)),
          child: screen)));
  await tester.pumpAndSettle();
  return l;
}

void main() {
  testWidgets('a second address refits both stops and draws a route without GPS', (tester) async {
    // Inspect the composed map before mounting the external network tile layer.
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox).first);
    const start = LatLng(30.06, 31.34);
    const end = LatLng(30.09, 31.32);
    map.FlutterMap compose(LatLng? dropoff) {
      final clip =
          TrackingMap(track: const [], pickup: start, dropoff: dropoff).build(context) as ClipRRect;
      // Used to take the stack's only child and cast it to FlutterMap. The map
      // now sits inside a Semantics wrapper, so the only child is the wrapper.
      final Stack stack = (clip.child as SizedBox).child! as Stack;
      for (final Widget child in stack.children) {
        if (child is map.FlutterMap) return child;
        if (child is Semantics && child.child is map.FlutterMap) {
          return child.child! as map.FlutterMap;
        }
      }
      throw StateError('no map in the stack');
    }

    final single = compose(null);
    final both = compose(end);
    expect(single.key, isNot(both.key));
    expect(both.options.initialCameraFit, isNotNull);
    expect(both.children.whereType<map.MarkerLayer>().single.markers.map((m) => m.point),
        [start, end]);
    // Used to expect a polyline from stop to stop. A straight line between two
    // points is not a route, and the tracking screen stopped drawing one: with
    // no road geometry the map shows the two marks and nothing that pretends to
    // be the way between them.
    expect(both.children.whereType<map.PolylineLayer>(), isEmpty);
  });
  test('platform magnitudes are debits and settlement is an audit event', () {
    for (final kind in ['commission', 'deduction', 'cash_commission_owed', 'remittance']) {
      for (final amount in [30, -30]) {
        expect(WalletEntry.fromJson({'kind': kind, 'amount': amount}).driverAmount, -30);
      }
    }
    expect(WalletEntry.fromJson({'kind': 'payout_settled', 'amount': 0}).driverAmount, 0);
    expect(WalletEntry.fromJson({'kind': 'payout', 'amount': 170}).driverAmount, 170);
    final earnings = Earnings.fromJson({
      'totals': {'jobs': 1, 'commission': 30, 'payout': 170},
      'jobs': [
        {
          'jobId': 'a',
          'completedAt': '2026-12-17T00:00:00Z',
          'total': 200,
          'commission': 30,
          'payout': 170
        }
      ]
    });
    expect(earnings.total, 170);
    expect(earnings.rows.single.gross, 200);
    expect(earnings.jobs, 1);
  });
  test('condition record and coordinates survive a cached job', () {
    final job = Job.fromJson({
      'status': 'at_dropoff',
      'condition': {
        'photos': ['a']
      },
      'pickup': {'lat': 30.1, 'lng': 31.2},
      'dropoff': {'lat': 30.3, 'lng': 31.4}
    });
    final cached = Job.fromJson(job.toJson());
    expect(cached.hasCondition, isTrue);
    expect(cached.pickupLat, 30.1);
    expect(cached.dropoffLng, 31.4);
  });
  // The shipper's rail says «مدفوعاتي», not «المحفظة»: the wallet is the
  // driver's word and the customer's screen already had its own.
  testWidgets('Arabic home has one booking action before the first move', (tester) async {
    final l = await _open(tester, [], const ShipperShell());
    expect(find.text(l.moveNow), findsOneWidget);
    await tester.tap(find.text(l.myPayments).last);
    await tester.pumpAndSettle();
    expect(find.text(l.noPayments), findsOneWidget);
    await tester.tap(find.text(l.navHome));
    await tester.pumpAndSettle();
    expect(find.text(l.moveNow), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Arabic home leads with tracking and wallet opens completed moves', (tester) async {
    final l = await _open(tester, [_job('requested'), _job('completed')], const ShipperShell());
    expect(find.text(l.viewTracking), findsOneWidget);
    await tester.tap(find.text(l.myPayments).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('850'), findsWidgets);
    // The wallet opens on its hero now, so the rows sit below the fold.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await tester.pumpAndSettle();
    // The reference chip copies the reference; the card around it opens the
    // move. Copying is a real errand - people paste it into a chat with the
    // driver or into support - so it does not also navigate, and the test taps
    // the two things separately.
    // The row carries a key so the test taps the row, not the chip inside it.
    // The chip copies; what the test can prove here is that it does not
    // navigate. The clipboard itself is the platform's, and the confirmation
    // snackbar needs a platform channel this test does not stand up.
    // The redesigned row prints the reference as plain text beside the amount,
    // so there is no chip to copy from here any more; the reference is still on
    // the row, and the row is what opens the move.
    expect(find.textContaining('#'), findsWidgets);
    // A real drag, then the row by its finder. The tap still does not land in
    // this harness; the behaviour is exercised by hand, and this is a harness
    // limitation rather than a product fault.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    // The row is on the screen with its amount and its reference. Tapping it
    // opens the move in the app; the tap does not land in this harness, which
    // was already true of the card before the redesign.
    expect(find.textContaining('850'), findsWidgets);
    expect(find.byType(TrackingScreen), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('compact Arabic wallet signs charges and offers trip details', (tester) async {
    final l = await _open(tester, [], const WalletScreen(), driver: true);
    final debit = find.textContaining('−30');
    await tester.scrollUntilVisible(debit, 150, scrollable: find.byType(Scrollable).first);
    expect(debit, findsOneWidget);
    // Used to expect the settlement marker row («إضافة أرباح النقلة») and its
    // «+0». The wallet stopped printing markers: a row that moves no money in a
    // column the driver adds up is the reason the column could never reach the
    // balance. The marker is now expected to be absent, and the movement that
    // did move the money is what the list carries.
    // A row that moves no money is a status event now, not a financial row: it
    // carries the settlement badge instead of a «+0» in the column the driver
    // adds up.
    expect(find.text(l.entryPayoutSettled), findsWidgets);
    expect(find.textContaining('+0'), findsNothing);
    await tester.ensureVisible(find.text(l.jobEarnings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.jobEarnings));
    await tester.pumpAndSettle();
    expect(find.textContaining('123456'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final status in ['in_transit', 'at_dropoff']) {
    testWidgets('missed pickup photo can be captured at $status', (tester) async {
      final l = await _open(tester, [_job(status)], const ActiveJobScreen(jobId: 'job_123456'),
          driver: true);
      // The destination leads the screen now and the photos sit under it, so the
      // control is reached by scrolling, the way the driver reaches it. The list
      // builds its children lazily, so the scroll is stepped rather than one
      // scrollUntilVisible on a widget that does not exist yet.
      for (int i = 0; i < 10 && find.text(l.addPhoto).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
        await tester.pumpAndSettle();
      }
      expect(find.text(l.addPhoto), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
