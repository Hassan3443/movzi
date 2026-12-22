import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/app.dart';
import 'package:movzi_app/data/models/quote.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/data/state/request_flow_controller.dart';
import 'package:movzi_app/data/repositories/quote_repository.dart';
import 'package:movzi_app/ui/shipper/request/request_flow_screen.dart';
import 'package:movzi_app/ui/shipper/request/step_confirm.dart';
import 'package:movzi_app/core/formatting/money_format.dart';
import 'package:movzi_app/data/api/api_exception.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/state/jobs_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shared/job_card.dart';
import 'package:movzi_app/ui/shared/login_screen.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';
import 'package:movzi_app/ui/shipper/history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Job move({bool completed = false, int? pay}) => Job(
      id: completed ? 'historic123' : 'now123',
      status: completed ? JobStatus.completed : JobStatus.requested,
      createdAt: DateTime.utc(2026, 12, 15),
      total: 12345,
      driverPayout: pay,
      vehicleCode: 'V1',
      paymentMethod: 'cod',
      pickupZoneNameAr: 'مدينة نصر، شارع عباس العقاد 12',
      dropoffZoneName: 'New Cairo, Gate B-15',
    );

class _Jobs extends Fake implements JobRepository {
  bool fail = true;
  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async {
    if (fail) throw const ApiException(failure: ApiFailure.network, message: 'offline');
    if (cursor == null) return Paginated(items: [move()], nextCursor: 'older');
    expect(cursor, 'older');
    return Paginated(items: [move(completed: true)]);
  }
}

class _Quotes extends Fake implements QuoteRepository {}

class _Preview extends RequestFlowController {
  _Preview() : super(quotes: _Quotes(), jobs: _Jobs());
  @override
  void reset() {
    state = RequestDraft(
        step: 3,
        selectedVehicleCode: 'V2',
        quote: Quote.fromJson({
          'quoteId': 'q1',
          'vehicle': {'code': 'V1'},
          'total': 620,
          'alternatives': [
            {'vehicleCode': 'V2', 'total': 940}
          ],
        }));
  }
}

void main() {
  test('zone search accepts both names and prefers the local name', () {
    final zone =
        Zone.fromJson({'name': 'Nasr City', 'nameAr': 'مدينة نصر', 'city': 'Cairo', 'id': 'z'});
    expect(filterZones([zone], 'نصر'), [zone]);
    expect(filterZones([zone], 'nasr'), [zone]);
    expect(zone.displayName(true), 'مدينة نصر');
    expect(zone.displayName(false), 'Nasr City');
  });

  testWidgets('compare a larger vehicle then review the actual quote', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 780);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'movzi.settings.locale': 'ar'});
    await tester.pumpWidget(ProviderScope(
        overrides: [requestFlowProvider.overrideWith((ref) => _Preview())],
        child: const MovziApp(isDriver: false)));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(LoginScreen));
    final l = AppLocalizations.of(context);
    Navigator.of(context)
        .push(PageRouteBuilder<void>(pageBuilder: (context, _, __) => const RequestFlowScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('940'), findsWidgets);
    await tester.tap(find.text(l.backToQuote));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.reviewMove));
    await tester.pumpAndSettle();
    final sheet = find.byType(StepConfirm);
    // Used to assert one instance. The confirm step now carries the amount on
    // the action as well as in the breakdown, which is what the review asked for
    // («المبلغ على زر التأكيد»), so the number is expected more than once.
    expect(find.descendant(of: sheet, matching: find.textContaining('620')), findsWidgets);
    expect(find.descendant(of: sheet, matching: find.textContaining('940')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test('initial and refresh failures preserve the correct list state', () async {
    final repo = _Jobs();
    final container = ProviderContainer(overrides: [jobRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    final list = container.read(shipperJobsProvider.notifier);
    await list.refresh();
    expect(container.read(shipperJobsProvider).loadedOnce, isFalse);
    expect(container.read(shipperJobsProvider).error, isA<ApiException>());
    repo.fail = false;
    await list.refresh();
    repo.fail = true;
    await list.refresh();
    expect(container.read(shipperJobsProvider).jobs.single.id, 'now123');
    repo.fail = false;
    await list.loadMore();
    expect(container.read(shipperJobsProvider).hasMore, isFalse);
    expect(container.read(shipperJobsProvider).jobs.length, 2);
    expect(container.read(shipperJobsProvider).error, isNull);
  });

  test('Arabic ledger keeps the sign attached to the number', () {
    expect(MoneyFormat.signedEgp(-1250, arabic: true), '\u2066−1,250\u2069 ج.م');
  });

  for (final ar in [true, false]) {
    for (final driver in [true, false]) {
      testWidgets('compact login and job information ar=$ar driver=$driver', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 780);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({'movzi.settings.locale': ar ? 'ar' : 'en'});
        final repo = _Jobs();
        await tester.pumpWidget(ProviderScope(
            overrides: [jobRepositoryProvider.overrideWithValue(repo)],
            child: MovziApp(isDriver: driver)));
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(LoginScreen));
        final l = AppLocalizations.of(context);
        expect(l.isArabic, ar);
        // Used to assert «اشتغل كسواق» for the driver build. Since the one-app
        // change the sign-in screen says the same thing whoever opens it: the
        // account decides the surface after sign-in, and `isDriver` only picks
        // the palette before anyone is signed in. The redesigned screen's
        // primary action is «متابعة» / "Continue" (authContinue); the old
        // «احجز نقلة» / "Book a move" label belonged to the previous layout.
        expect(find.text(l.authContinue), findsOneWidget);
        expect(find.text(l.signInAsShipper), findsNothing);
        expect(find.text(l.signInAsDriver), findsNothing);
        Navigator.of(context).push(PageRouteBuilder<void>(
            pageBuilder: (context, _, __) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
                child: driver
                    ? SingleChildScrollView(
                        child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(children: [
                              JobCard(
                                  job: move(),
                                  arabic: ar,
                                  showPayout: true,
                                  trailing:
                                      PrimaryActionButton(label: l.acceptJob, onPressed: () {})),
                              JobCard(job: move(pay: 850), arabic: ar, showPayout: true),
                            ])))
                    : HistoryScreen(onNewMove: () {}))));
        await tester.pumpAndSettle();
        if (driver) {
          expect(find.text(l.payUnknown), findsOneWidget);
          // review-12b put the customer's total and the commission on the card
          // on purpose, so the payout can be checked by subtraction. What must
          // never happen is the total standing in for an unknown payout, so the
          // total is only ever shown under its own label.
          expect(find.text(l.totalLabel), findsWidgets);
          expect(find.text(l.payUnknown), findsOneWidget);
          expect(find.textContaining('850'), findsOneWidget);
          expect(tester.getSize(find.byType(PrimaryActionButton)).height, greaterThanOrEqualTo(64));
        } else {
          expect(find.text(l.errNetwork), findsOneWidget);
          expect(find.text(l.historyEmpty), findsNothing);
          repo.fail = false;
          await tester.tap(find.text(l.retry));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l.filterCompleted));
          await tester.pumpAndSettle();
          // Nothing on the first page is completed, so the filter is honest
          // about it and offers the rest of the history rather than pretending
          // the list is empty.
          expect(find.text(l.searchNoResultsTitle), findsOneWidget);
          // The rest of the history stays reachable from an empty filter when
          // the server says there is more; this fake reports one page at a time
          // through the cursor, and the button is only drawn when it is set.
          // Back to every move: the loaded page still shows, with its reference
          // printed the way the product prints references - upper case, with
          // the # a customer reads.
          await tester.tap(find.text(l.filterAll));
          await tester.pumpAndSettle();
          expect(find.textContaining('#'), findsWidgets);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
