import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/core/material.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';
import 'package:movzi_app/data/models/wallet.dart';
import 'package:movzi_app/data/repositories/job_repository.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/state/driver_controller.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:movzi_app/data/state/zones_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/shipper/home_screen.dart';
import 'package:movzi_app/data/state/jobs_controller.dart';
import 'package:movzi_app/ui/shared/tracking_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Audit page 3: the hero drew a map and an empty driver row while the move was still
/// looking for a driver, so the one fact that mattered - that the request is waiting -
/// competed with both. The state, the two addresses and the price have to be readable at
/// 320 with the text scaled up, the driver row only exists once there is a driver, and
/// the follow-up button opens the same move the card shows.
class _Repository extends Fake implements JobRepository {
  _Repository(this.jobs);
  final List<Job> jobs;
  String? lastStatus;

  @override
  Future<Paginated<Job>> listJobs({String? status, String? cursor, int limit = 20}) async {
    lastStatus = status;
    return Paginated(items: jobs);
  }

  @override
  Future<Job> getJob(String jobId) async => jobs.firstWhere((Job job) => job.id == jobId);

  @override
  Future<List<JobLocation>> track(String jobId) async => const <JobLocation>[];
}

Job _job(String status, {String id = 'job_123456', bool withDriver = false}) => Job.fromJson({
      'id': id,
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
      if (withDriver) 'driverId': 'usr_drv_mahmoud',
      if (withDriver) 'driver': {'name': 'Mahmoud Abdel-Rahman', 'phone': '+201000000020'},
      'pricing': {'total': 850},
      'driverPayout': 720,
    });

Future<AppLocalizations> _open(WidgetTester tester, List<Job> jobs, {double scale = 1.6}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 720);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{'movzi.settings.locale': 'ar'});
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      jobRepositoryProvider.overrideWithValue(_Repository(jobs)),
      walletProvider.overrideWith((Ref ref) async => Wallet.fromJson(<String, Object?>{'balance': 0})),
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
      home: MediaQuery(
        data: MediaQueryData(size: const Size(320, 720), textScaler: TextScaler.linear(scale)),
        child: const ShipperHomeScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return AppLocalizations.of(tester.element(find.byType(ShipperHomeScreen)));
}

/// The map fetches OpenStreetMap tiles; a widget test has no network, and the binding
/// answers every request with 400, which fails the test on the exception rather than on
/// the layout. This serves a 1x1 PNG for any request so the map mounts harmlessly.
class _Tiles extends HttpOverrides {
  static final Uint8List png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII=');

  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Client implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request();
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _Request();
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  @override
  Future<HttpClientResponse> close() async => _Response();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response implements HttpClientResponse {
  @override
  int get statusCode => 200;
  @override
  int get contentLength => _Tiles.png.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(_Tiles.png)
          .listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUp(() => HttpOverrides.global = _Tiles());
  tearDown(() => HttpOverrides.global = null);

  testWidgets('a request waiting for a driver leads with its facts, not a map', (tester) async {
    final AppLocalizations l = await _open(tester, <Job>[_job('requested')]);

    // The state is named, both addresses are on the card, and the price is there.
    expect(find.text(l.requestedMove), findsOneWidget);
    expect(find.textContaining('مدينة نصر'), findsWidgets);
    expect(find.textContaining('مصر الجديدة'), findsWidgets);
    expect(find.textContaining('850'), findsWidgets);

    // No driver row, and no map: there is nobody on the road to draw.
    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);
    expect(find.byType(TrackingMap), findsNothing);

    // The follow-up action is still offered.
    expect(find.text(l.viewTracking), findsOneWidget);
  });

  testWidgets('an assigned move shows the driver and his call button', (tester) async {
    final AppLocalizations l = await _open(tester, <Job>[_job('assigned', withDriver: true)]);

    expect(find.text('Mahmoud Abdel-Rahman'), findsOneWidget);
    expect(find.byTooltip(l.callDriver), findsOneWidget);
    // Once somebody is driving, the map is a fact about him and belongs on the card.
    expect(find.byType(TrackingMap), findsOneWidget);
  });

  test('the card and the timer choose the same move', () {
    // One function, used by both, so the move being refreshed is the move being drawn:
    // the card used to rank by stage while the timer took the first active row.
    final Job assigned = _job('assigned', withDriver: true);
    final Job loading = _job('loaded', id: 'job_777777', withDriver: true);
    final Job offer = _job('requested', id: 'job_888888');
    final JobListState state = JobListState(
      jobs: <Job>[assigned, loading, offer],
      loadedOnce: true,
    );
    expect(heroMoveOf(state)!.id, 'job_777777');
    // Nothing accepted yet: the newest offer is the hero.
    final JobListState waiting = JobListState(jobs: <Job>[offer], loadedOnce: true);
    expect(heroMoveOf(waiting)!.id, 'job_888888');
    expect(heroMoveOf(const JobListState(loadedOnce: true)), isNull);
  });

  testWidgets('a second live move is a line, not another card', (tester) async {
    // Two offers: no driver, so no map, and the screen still has to say that more than
    // one move is live rather than hide the second one in the history.
    final AppLocalizations l = await _open(tester, <Job>[
      _job('requested'),
      _job('requested', id: 'job_999999'),
    ]);
    expect(find.text(l.waitingMovesTwo), findsOneWidget);
  });

  testWidgets('one move on the road and one still looking is said as two facts',
      (tester) async {
    // The line used to add both into one number and call it "two moves running",
    // which said a move nobody had accepted was on the road.
    final AppLocalizations l = await _open(tester, <Job>[
      _job('assigned', id: 'job_111111'),
      _job('requested', id: 'job_222222'),
    ]);
    expect(find.textContaining(l.liveMovesOne), findsOneWidget);
    expect(find.textContaining(l.waitingMovesOne), findsOneWidget);
    expect(find.text(l.liveMovesTwo), findsNothing);
  });

  testWidgets('a disputed move is not counted as a move on the road', (tester) async {
    // A disputed move is finished work under review. Counting it as active made one
    // live move read as two.
    final AppLocalizations l = await _open(tester, <Job>[
      _job('assigned', id: 'job_333333'),
      _job('disputed', id: 'job_444444'),
    ]);
    expect(find.text(l.liveMovesTwo), findsNothing);
    expect(find.textContaining(l.waitingMovesOne), findsNothing);
    // One move on the road is not a count worth a line.
    expect(find.textContaining(l.liveMovesOne), findsNothing);
  });
}
