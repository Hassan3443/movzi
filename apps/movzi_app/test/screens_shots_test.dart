import 'dart:async' hide Zone;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:movzi_app/ui/shared/tracking_map.dart';
import 'package:movzi_app/ui/driver/job_feed_screen.dart';
import 'package:movzi_app/ui/ops/ops_disputes_tab.dart';
import 'package:movzi_app/ui/ops/ops_review.dart';
import 'package:movzi_app/ui/ops/ops_kyc_tab.dart';
import 'package:movzi_app/app.dart';
import 'package:movzi_app/core/config/vehicle_classes.dart';
import 'package:movzi_app/data/models/driver_profile.dart';
import 'package:movzi_app/data/models/zone.dart';
import 'package:movzi_app/data/state/request_flow_controller.dart';
import 'package:movzi_app/ui/driver/onboarding/kyc_screen.dart';
import 'package:movzi_app/ui/shipper/request/request_flow_screen.dart';
import 'package:movzi_app/ui/shared/truck_load_bar.dart';
import 'package:movzi_app/ui/shared/vehicle_class_icon.dart';
import 'package:movzi_app/core/product.dart';
import 'package:movzi_app/core/formatting/cairo_date.dart';
import 'package:movzi_app/data/api/api_client.dart';
import 'package:movzi_app/data/local/location_service.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/driver/pod_success_screen.dart';
import 'package:movzi_app/ui/driver/recipient_sign_screen.dart';
import 'package:movzi_app/ui/shared/primary_action_button.dart';
import 'package:movzi_app/ui/shared/signature_pad.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_root.dart';

/// One render per page of the product, at 390x844, Arabic, through the real app
/// root and the real navigation. The data comes from a seeded transport, so
/// every screen is filled with Egyptian names, Cairo addresses and EGP prices
/// rather than empty states.
///
/// The screens are reached the way a person reaches them: the session is seeded
/// in the same store the app reads at boot, so AuthGate opens the shell the
/// account's role earns, and the tabs are tapped. Nothing is pumped in isolation.

const String _phone = '+201012345678';

/// The role the booted session belongs to. /me echoes it back, because the app
/// refreshes the profile on boot and a shipper answer here would quietly turn a
/// driver build into the customer surface.
String _role = 'shipper';

/// A driver with nothing on the board, for the empty state as its own page.
bool _emptyDriver = false;

/// A driver who has turned requests off, for the offline home.
bool _driverOffline = false;

/// Two addresses the customer kept, for the address book render.
bool _seededAddresses = false;

/// The stage the seeded live move is at, when a render needs one other than the
/// default in-transit.
String? _driverStage;

/// Whether the driver has said he took the cash on the pod fixture job.
bool _podCashRecorded = false;

/// Whether the seeded in-transit move has reached the dropoff. The status is
/// advanced through the app's own button, so the proof sheet is reached the way
/// a driver reaches it.
bool _atDropoff = false;

/// True while a screen is rendered for an account with no moves at all.
bool _emptyShipper = false;

/// The stage of the one customer move the render is about, for the tracking
/// state matrix. Null means the ordinary seeded move list.
String? _shipperStage;

Map<String, Object?> _user(String role, String name, String phone) => <String, Object?>{
      'id': 'usr_$role',
      'name': name,
      'phone': phone,
      'role': role,
    };

/// Seeded times are relative to the moment the suite starts. The screens print
/// "25 minutes ago" beside them, so a golden can drift by one when the suite is
/// re-run in a later minute; the render set is regenerated as a whole, so the
/// images in one PDF always agree with each other.
DateTime _ago(Duration d) =>
    (CairoDate.pinnedNow ?? DateTime.now().toUtc()).subtract(d);

/// The English name of a zone, keyed by the Arabic name the fixtures use.
///
/// Mirrors the backend zone table: the same eight areas the app's picker offers,
/// so an English screen reads "Nasr City to Maadi" rather than
/// "مدينة نصر to المعادي".
const Map<String, String> _zoneNamesEn = <String, String>{
  'مدينة نصر': 'Nasr City',
  'المعادي': 'Maadi',
  'الشيخ زايد': 'Sheikh Zayed',
  'الزمالك': 'Zamalek',
  'مصر الجديدة': 'Heliopolis',
  'التجمع الخامس': 'Fifth Settlement',
  'وسط البلد': 'Downtown',
  'شبرا الخيمة': 'Shubra El Kheima',
  'المهندسين': 'Mohandessin',
  'العبور': 'Obour',
  'سموحة': 'Smouha',
  'القاهرة الجديدة': 'New Cairo',
};

/// Roughly where each zone sits, so the route on a screen matches the two
/// zones it names. Real coordinates for the areas, not a made-up line.
const Map<String, List<double>> _zonePoints = <String, List<double>>{
  'مدينة نصر': <double>[30.0511, 31.3656],
  'المعادي': <double>[29.9602, 31.2569],
  'الشيخ زايد': <double>[30.0123, 30.9723],
  'الزمالك': <double>[30.0609, 31.2197],
  'مصر الجديدة': <double>[30.0910, 31.3352],
  'التجمع الخامس': <double>[30.0074, 31.4913],
  'وسط البلد': <double>[30.0459, 31.2400],
  'شبرا الخيمة': <double>[30.1286, 31.2422],
  'المهندسين': <double>[30.0596, 31.2001],
  'العبور': <double>[30.2285, 31.4725],
  'سموحة': <double>[31.2146, 29.9509],
  'القاهرة الجديدة': <double>[30.0300, 31.4700],
};

Map<String, Object?> _zonePoint(String address) {
  final String zone = address.split('،').first.trim();
  final List<double>? point = _zonePoints[zone];
  return point == null
      ? const <String, Object?>{}
      : <String, Object?>{'lat': point[0], 'lng': point[1]};
}

String _latinZone(String address) {
  final String zone = address.split('،').first.trim();
  return _zoneNamesEn[zone] ?? 'Cairo';
}

Map<String, Object?> _job({
  required String id,
  required String status,
  required String pickup,
  required String dropoff,
  required int total,
  String? driver,
  String? driverPhone,
  String? receiver,
  String? receiverPhone,
  Duration age = const Duration(hours: 3),
}) =>
    <String, Object?>{
      'id': id,
      'status': status,
      'createdAt': _ago(age).toIso8601String(),
      'lastActivityAt': _ago(const Duration(minutes: 6)).toIso8601String(),
      // Coordinates, so the hero map can draw the route. Without them the home
      // screen says the move's location is unavailable - true of the payload,
      // wrong about the move, and the first thing a customer sees.
      'pickup': <String, Object?>{'address': pickup, ..._zonePoint(pickup)},
      'dropoff': <String, Object?>{'address': dropoff, ..._zonePoint(dropoff)},
      'pickupAddress': pickup,
      'dropoffAddress': dropoff,
      'pickupZoneNameAr': pickup.split('،').first,
      'dropoffZoneNameAr': dropoff.split('،').first,
      // The API sends the zone twice, Latin and Arabic, and the screen picks by
      // locale. The fixture used to hand the Arabic name to both, so every
      // English shot printed an Arabic zone. The Latin name comes from the same
      // table the app's own zone list uses.
      'pickupZoneName': _latinZone(pickup),
      'dropoffZoneName': _latinZone(dropoff),
      'commission': _split(total).commission,
      'driverPayout': _split(total).payout,
      'total': total,
      'distanceKm': 14.5,
      'vehicleCode': 'pickup',
      'paymentMethod': 'cod',
      // The receiver's code, which the API hands the owning shipper on a live
      // move. The public tracking link never carries it.
      // The server hands the shipper the code once the van is on its way to the
      // door, not while a driver is still being found. A fixture that carried it
      // from the first screen taught the reader the code is ordinary information.
      if (<String>['in_transit', 'at_dropoff', 'delivered', 'completed'].contains(status))
        'otpCode': '4182',
      'items': <Map<String, Object?>>[
        <String, Object?>{'category': 'furniture', 'quantity': 2, 'weightKg': 40},
      ],
      // A finished move carries its evidence: two delivery photos and the
      // receiver's signature. The bytes are the harness's own drawings of boxes,
      // not photographs of a real delivery - placeholders, and the report and the
      // final document say so. What matters here is the time: the photos are
      // taken at the door, so they precede the moment the delivery was recorded,
      // never follow it.
      if (<String>['delivered', 'completed', 'disputed'].contains(status))
        'proof': <String, Object?>{
          'id': 'proof-$id',
          'photoUrls': <String>[
            'http://proof.invalid/proof_1.png',
            'http://proof.invalid/proof_2.png',
          ],
          'signatureUrl': 'http://proof.invalid/proof_1.png',
          // The same instant the delivery was recorded: in a real move the photos
          // are taken seconds before the driver closes it, and the two clocks on
          // one screen must never disagree about the order of events.
          'capturedAt': _ago(const Duration(minutes: 6)).toIso8601String(),
          'otpVerified': true,
          'withinGeofence': true,
        },
      // The id is what marks a move as having a driver at all: without it the
      // home hero printed "on the road" and, under it, "drivers nearby have your
      // request" - a move cannot be on the road before someone accepted it.
      if (driver != null)
        'driver': <String, Object?>{'id': 'drv_$id', 'name': driver, 'phone': driverPhone},
      if (receiver != null) 'receiver': <String, Object?>{'name': receiver, 'phone': receiverPhone},
      'events': <Map<String, Object?>>[
        <String, Object?>{'status': 'requested', 'at': _ago(age).toIso8601String()},
      ],
    };

/// The order the move's own state machine advances in, and how long ago each
/// step happened. One chain, used by every state below, so a move that is "in
/// transit" shows the pickup behind it and never a step it has not reached.
const List<String> _stageOrder = <String>[
  'requested',
  'assigned',
  'en_route_pickup',
  'at_pickup',
  'loaded',
  'in_transit',
  'at_dropoff',
  'delivered',
  'completed',
];

const Map<String, int> _stageMinutesAgo = <String, int>{
  'requested': 40,
  'assigned': 36,
  'en_route_pickup': 31,
  'at_pickup': 24,
  'loaded': 18,
  'in_transit': 13,
  'at_dropoff': 7,
  'delivered': 5,
  'completed': 4,
};

/// The platform's split of a fare, exactly as the server computes it
/// (`priceJob` in backend/src/domain/pricing.ts): fifteen percent, rounded, and the
/// driver keeps the rest.
///
/// Every fixture that shows money calls this. The harness used to invent its own
/// percentage - ten percent in one place, a hand-typed 40 in another, a hand-typed 335
/// in a third - which is how one 395 EGP move appeared with 40 EGP of commission on the
/// request cards, 60 on the receipt, and 59 wherever the arithmetic happened to be done
/// properly. The document then showed all three, and the reader was right to call it a
/// contradiction.
({int commission, int payout}) _split(int total) {
  final int commission = (total * 0.15).round();
  return (commission: commission, payout: total - commission);
}

/// The trip fee a cancellation before loading carries: ten percent of the move, all of
/// it to the driver (`TRIP_FEE_RATE` in backend/src/domain/cancellation.ts). It is not
/// the platform's commission, and the two used to share a variable here.
int _tripFee(int total) => (total * 0.1).round();

/// The one move a tracking-state render is about: the same move, at the stage
/// named. The money and the cancellation terms come from the server's own rules
/// (price 395, ten percent commission, and after loading the charge is the
/// move's total with the driver's share going back to him).
Map<String, Object?> _stageJob(String key) {
  const int total = 395;
  // Two different numbers, two different names: the trip fee a cancellation before
  // loading carries, and the driver's share of the whole move. Calling both of them
  // "commission" is what put 40 EGP where 59 belonged.
  final int tripFee = _tripFee(total);
  final int payout = _split(total).payout;
  // `key` names the state the render is about; the wire status is what the app
  // is told. A cancellation has two shapes - nothing loaded, and the goods
  // already on the van - so it gets two keys over one status.
  final bool cancelled = key == 'cancelled' || key == 'cancelled_after';
  final bool loaded = key == 'cancelled_after' ||
      (!cancelled &&
          _stageOrder.indexOf(key) >= _stageOrder.indexOf('loaded'));
  final String wire = cancelled ? 'cancelled' : key;
  // The last step the move actually reached, which is where its timeline stops.
  final String stage = key == 'disputed'
      ? 'delivered'
      : cancelled
          ? (loaded ? 'in_transit' : 'at_pickup')
          : key;
  final bool hasDriver =
      !<String>['requested', 'draft', 'quoted'].contains(wire);
  final Map<String, Object?> job = _job(
    id: 'MVZ-2520',
    status: wire,
    pickup: 'المعادي، شارع 9، عمارة 14',
    dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
    total: total,
    driver: hasDriver ? 'محمود عبد العال' : null,
    driverPhone: hasDriver ? '+201001234567' : null,
    receiver: 'سارة منصور',
    receiverPhone: '+201112223334',
    age: const Duration(minutes: 40),
  );
  final List<String> reached = <String>[
    for (final String s in _stageOrder)
      if (_stageMinutesAgo[s]! >= _stageMinutesAgo[stage]!) s,
  ];
  job['events'] = <Map<String, Object?>>[
    for (final String s in reached)
      <String, Object?>{
        'status': s,
        'at': _ago(Duration(minutes: _stageMinutesAgo[s]!)).toIso8601String(),
        'actorRole': s == 'requested' ? 'shipper' : 'driver',
      },
  ];
  if (cancelled) {
    job['cancelledAt'] = _ago(const Duration(minutes: 6)).toIso8601String();
    job['cancelReason'] = loaded
        ? 'العميل اتصل يقول الأوضة اتأجرت والعفش مش هينزل'
        : 'السواق اتأخر ساعة عن الميعاد وقعدت مستني في الشارع';
    // Both tiers, straight from termsFor: after loading the charge is the whole
    // move and the goods go back; before it, a trip fee and nothing to return.
    job['cancellation'] = <String, Object?>{
      'charge': loaded ? total : tripFee,
      'compensation': <String, Object?>{
        'amount': loaded ? payout : tripFee,
        'status': 'owed',
        'collectedAt': null,
      },
      'returnRequired': loaded,
      'return': null,
      'legacy': false,
    };
    if (loaded) job['driverPayout'] = payout;
  }
  if (key == 'disputed') {
    job['dispute'] = <String, Object?>{
      'reason': 'الدولاب اتخبط من ناحية اليمين والخدش مش موجود في صور التسليم',
      'photos': <String>['http://proof.invalid/proof_1.png'],
      'raisedAt': _ago(const Duration(minutes: 3)).toIso8601String(),
    };
  }
  return job;
}

/// The seeded transport. Every path the screens ask for answers with plausible
/// data; nothing here reaches the network.
Future<http.Response> _seed(http.Request req) async {
  final String path = req.url.path;
  Object? body;

  // The customer's own complaints (§9-10). Scoped on the server, so the fixture
  // is one customer's cases: the counts are the ones the chips show, and the
  // detail fixture is the same case the list row describes.
  if (path.endsWith('/complaints') && req.method == 'GET') {
    final String state = req.url.queryParameters['state'] ?? 'all';
    final List<Map<String, Object?>> rows = <Map<String, Object?>>[
      <String, Object?>{
        'jobId': 'MVZ-2391',
        'state': 'open',
        'reason': 'الدولاب وصل وفيه كسر من الجنب، والكرتونة كانت مفتوحة.',
        'category': 'damaged',
        'photos': <String>['/media/ops/complaint.png'],
        'raisedAt': '2026-12-19T14:20:00.000Z',
        'updatedAt': '2026-12-19T14:20:00.000Z',
        'pickup': 'المعادي، شارع 9، عمارة 14',
        'dropoff': 'مدينة نصر، عباس العقاد، برج النخيل',
        'canAppeal': false,
      },
      <String, Object?>{
        'jobId': 'MVZ-2388',
        'state': 'resolved',
        'reason': 'الترابيزة وصلت وفيها خدش كبير على السطح.',
        'category': 'damaged',
        'photos': <String>['/media/ops/complaint.png'],
        'raisedAt': '2026-12-16T09:05:00.000Z',
        'updatedAt': '2026-12-18T11:30:00.000Z',
        'resolvedAt': '2026-12-18T11:30:00.000Z',
        'outcome': 'upheld_shipper',
        'note': 'الخدش واضح في صور التسليم، والتعويض اتعتمد.',
        'compensation': <String, Object?>{'amount': 150, 'paidTo': 'shipper', 'status': 'pending'},
        'pickup': 'الزمالك، شارع البرازيل',
        'dropoff': 'الشيخ زايد، الحي الأول',
        'canAppeal': true,
      },
      <String, Object?>{
        'jobId': 'MVZ-2377',
        'state': 'awaiting_info',
        'reason': 'الدولاب وصل وفيه كسر من الجنب، والكرتونة كانت مفتوحة.',
        'category': 'damaged',
        'photos': <String>['/media/ops/complaint.png'],
        'raisedAt': '2026-12-19T14:20:00.000Z',
        'updatedAt': '2026-12-19T16:10:00.000Z',
        'pickup': 'المعادي، شارع 9، عمارة 14',
        'dropoff': 'مدينة نصر، عباس العقاد، برج النخيل',
        'canAppeal': false,
        'reference': 'CMP-1031',
        'shipmentReference': 'MVZ-2377',
        'infoRequest': <String, Object?>{
          'id': 'cir_1',
          'body': 'محتاجين صورة للكسر من قريب، وصورة الكرتونة زي ما وصلت.',
          'requestedAt': '2026-12-19T16:10:00.000Z',
        },
      },
      <String, Object?>{
        'jobId': 'MVZ-2364',
        'state': 'appealed',
        'reason': 'وصلت متأخرة عن الميعاد بساعة ونص.',
        'category': 'other',
        'photos': <String>[],
        'raisedAt': '2026-12-11T17:40:00.000Z',
        'updatedAt': '2026-12-13T10:00:00.000Z',
        'resolvedAt': '2026-12-12T16:15:00.000Z',
        'outcome': 'no_action',
        'note': 'التأخير كان بسبب غلق الطريق، ومفيش تعويض في الحالة دي.',
        'pickup': 'شبرا الخيمة، شارع الموقف',
        'dropoff': 'مدينة نصر، مصطفى النحاس',
        'appeal': <String, Object?>{'status': 'open', 'raisedAt': '2026-12-13T10:00:00.000Z'},
        'canAppeal': false,
      },
    ];
    final List<Map<String, Object?>> filtered = state == 'all'
        ? rows
        : rows.where((Map<String, Object?> row) => row['state'] == state).toList();
    body = <String, Object?>{
      'complaints': filtered,
      'counts': <String, Object?>{'all': 3, 'open': 1, 'resolved': 1, 'appealed': 1},
      'total': filtered.length,
      'page': 1,
      'pageSize': 20,
      'hasMore': false,
    };
  } else if (path.contains('/complaints/') && req.method == 'GET') {
    final String id = path.split('/complaints/').last;
    final bool decided = id == 'MVZ-2388';
    // Ops asked this customer a question and is waiting: the case is not stalled,
    // it is with him (decision 9).
    final bool awaiting = id == 'MVZ-2377';
    body = <String, Object?>{
      'complaint': <String, Object?>{
        'jobId': id,
        'state': awaiting ? 'awaiting_info' : (decided ? 'resolved' : 'open'),
        'reason': decided
            ? 'الترابيزة وصلت وفيها خدش كبير على السطح.'
            : 'الدولاب وصل وفيه كسر من الجنب، والكرتونة كانت مفتوحة.',
        'category': 'damaged',
        'photos': <String>['/media/ops/complaint.png'],
        'raisedAt': decided ? '2026-12-16T09:05:00.000Z' : '2026-12-19T14:20:00.000Z',
        'updatedAt': decided ? '2026-12-18T11:30:00.000Z' : '2026-12-19T14:20:00.000Z',
        'resolvedAt': decided ? '2026-12-18T11:30:00.000Z' : null,
        'outcome': decided ? 'upheld_shipper' : null,
        'note': decided ? 'الخدش واضح في صور التسليم، والتعويض اتعتمد.' : null,
        'compensation':
            decided ? <String, Object?>{'amount': 150, 'paidTo': 'shipper', 'status': 'pending'} : null,
        'pickup': decided ? 'الزمالك، شارع البرازيل' : 'المعادي، شارع 9، عمارة 14',
        'dropoff': decided ? 'الشيخ زايد، الحي الأول' : 'مدينة نصر، عباس العقاد، برج النخيل',
        'canAppeal': decided,
        'appealDeadline': decided ? '2026-12-21T11:30:00.000Z' : null,
        'priceTotal': decided ? 385 : 395,
        'reference': awaiting ? 'CMP-1031' : 'CMP-1024',
        'shipmentReference': id,
        'infoRequest': awaiting
            ? <String, Object?>{
                'id': 'cir_1',
                'body': 'محتاجين صورة للكسر من قريب، وصورة الكرتونة زي ما وصلت.',
                'requestedAt': '2026-12-19T16:10:00.000Z',
              }
            : null,
      },
      'shipment': <String, Object?>{'jobId': id},
      'timeline': decided
          ? <Map<String, Object?>>[
              <String, Object?>{'type': 'dispute_raised', 'at': '2026-12-16T09:05:00.000Z', 'state': 'done'},
              <String, Object?>{'type': 'dispute_resolved', 'at': '2026-12-18T11:30:00.000Z', 'state': 'done'},
              <String, Object?>{'type': 'dispute_settlement', 'at': '2026-12-18T11:30:00.000Z', 'state': 'done'},
            ]
          : <Map<String, Object?>>[
              <String, Object?>{'type': 'dispute_raised', 'at': '2026-12-19T14:20:00.000Z', 'state': 'done'},
              <String, Object?>{'type': 'dispute_decision', 'at': '', 'state': 'pending'},
            ],
      'appeal': <String, Object?>{
        'eligible': decided,
        'reason': decided ? null : 'not_resolved',
        'windowHours': 72,
        'perComplaint': 1,
        'appealsUsed': 0,
        'deadline': decided ? '2026-12-21T11:30:00.000Z' : null,
        'appeal': null,
      },
    };
  } else if (path.endsWith('/me')) {
    body = <String, Object?>{'user': _user(_role, _role == 'driver' ? 'محمود عبد العال' : 'حسن أشرف', _phone)};
  } else if (path.endsWith('/jobs') &&
      req.method == 'GET' &&
      _role == 'driver' &&
      (req.url.queryParameters['status'] ?? '').contains('request')) {
    body = <String, Object?>{
      'jobs': <Map<String, Object?>>[
        _job(
          id: 'MVZ-2492',
          status: 'requested',
          pickup: 'المهندسين، شارع جامعة الدول، برج 7',
          dropoff: 'العبور، الحي الأول، مجمع المخازن',
          total: 780,
          age: const Duration(minutes: 12),
        ),
        _job(
          id: 'MVZ-2491',
          status: 'requested',
          pickup: 'وسط البلد، شارع قصر النيل',
          dropoff: 'المعادي، زهراء المعادي، شارع 216',
          total: 425,
          age: const Duration(minutes: 26),
        ),
        _job(
          id: 'MVZ-2489',
          status: 'requested',
          pickup: 'شبرا الخيمة، شارع الموقف',
          dropoff: 'مدينة نصر، مصطفى النحاس',
          total: 520,
          age: const Duration(minutes: 41),
        ),
      ],
      'nextCursor': null,
    };
  } else if (path.endsWith('/jobs') && req.method == 'GET' && _role == 'driver' && _emptyDriver) {
    body = <String, Object?>{'jobs': <Object?>[], 'nextCursor': null};
  } else if (path.endsWith('/jobs') && req.method == 'GET' && _role == 'driver') {
    body = <String, Object?>{
      'jobs': <Map<String, Object?>>[
        _job(
          id: 'MVZ-2481',
          status: 'in_transit',
          pickup: 'المعادي، شارع 9، عمارة 14',
          dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
          total: 395,
          driver: 'محمود عبد العال',
          driverPhone: '+201001234567',
          receiver: 'سارة منصور',
          receiverPhone: '+201112223334',
          age: const Duration(minutes: 25),
        ),
        _job(
          id: 'MVZ-2402',
          status: 'completed',
          pickup: 'الزمالك، شارع البرازيل',
          dropoff: 'الشيخ زايد، الحي الأول',
          total: 385,
          age: const Duration(days: 3),
        ),
      ],
      'nextCursor': null,
    };
  } else if (path.endsWith('/jobs') && req.method == 'GET' && _shipperStage != null) {
    body = <String, Object?>{
      'jobs': <Map<String, Object?>>[_stageJob(_shipperStage!)],
      'nextCursor': null,
    };
  } else if (path.endsWith('/jobs') && req.method == 'GET' && _emptyShipper) {
    body = <String, Object?>{'jobs': <Object?>[], 'nextCursor': null};
  } else if (path.endsWith('/jobs') && req.method == 'GET') {
    body = <String, Object?>{
      'jobs': <Map<String, Object?>>[
        _job(
          id: 'MVZ-2481',
          status: 'in_transit',
          pickup: 'المعادي، شارع 9، عمارة 14',
          dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
          total: 395,
          driver: 'محمود عبد العال',
          driverPhone: '+201001234567',
          receiver: 'سارة منصور',
          receiverPhone: '+201112223334',
          age: const Duration(minutes: 25),
        ),
        _job(
          id: 'MVZ-2402',
          status: 'completed',
          pickup: 'الزمالك، شارع البرازيل',
          dropoff: 'الشيخ زايد، الحي الأول',
          total: 385,
          age: const Duration(days: 3),
        ),
        _job(
          id: 'MVZ-2318',
          status: 'completed',
          pickup: 'مصر الجديدة، الميرغني',
          dropoff: 'التجمع الخامس، البنفسج 3',
          total: 640,
          age: const Duration(days: 9),
        ),
        // A cancelled move, so the cancellation screen is photographed rather
        // than described. Paid online, so the refund line has something to say.
        <String, Object?>{
          ..._job(
            id: 'MVZ-2350',
            status: 'cancelled',
            pickup: 'المعادي، شارع 9، عمارة 14',
            dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
            total: 420,
            age: const Duration(days: 1),
          ),
          'cancelledAt': _ago(const Duration(hours: 8)).toIso8601String(),
          'cancelReason': 'السواق اتأخر ساعة عن الميعاد وقعدت مستني في الشارع',
          'paymentMethod': 'cod',
          'driverPayout': 42,
        },
        <String, Object?>{
          ..._job(
            id: 'MVZ-2388',
            status: 'completed',
            pickup: 'المعادي، شارع 9، عمارة 14',
            dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
            total: 420,
            age: const Duration(days: 2),
          ),
          'dispute': <String, Object?>{
            'flagged': true,
            'reason': 'الدولاب وصل مشروخ من الجنب والرجل مكسورة، والسواق مش راضي يرد على التليفون.',
            'photos': <String>[],
            'outcome': 'upheld_driver',
            'note': 'صور الاستلام بتوضح الشرخ كان موجود قبل التحميل.',
            'raisedAt': _ago(const Duration(days: 2)).toIso8601String(),
            'resolvedAt': _ago(const Duration(hours: 5)).toIso8601String(),
          },
        },
      ],
      'nextCursor': null,
    };
  } else if (path.endsWith('/appeal') && req.method == 'GET') {
    body = <String, Object?>{
      'eligible': true,
      'reason': null,
      'windowHours': 72,
      'perComplaint': 1,
      'appealsUsed': 0,
      'resolvedAt': _ago(const Duration(hours: 5)).toIso8601String(),
      'deadline': _ago(const Duration(hours: 5)).add(const Duration(hours: 72)).toIso8601String(),
      'appeal': null,
    };
  } else if (path.endsWith('/track')) {
    body = <String, Object?>{
      'items': <Map<String, Object?>>[
        <String, Object?>{'lat': 30.0330, 'lng': 31.2336, 'at': _ago(const Duration(minutes: 45)).toIso8601String()},
        <String, Object?>{'lat': 30.0185, 'lng': 31.2740, 'at': _ago(const Duration(minutes: 33)).toIso8601String()},
        <String, Object?>{'lat': 29.9970, 'lng': 31.3050, 'at': _ago(const Duration(minutes: 25)).toIso8601String()},
      ],
    };
  } else if (path.endsWith('/advance') && req.method == 'POST') {
    _atDropoff = true;
    body = <String, Object?>{
      'job': _job(
        id: 'MVZ-2481',
        status: 'at_dropoff',
        pickup: 'المعادي، شارع 9، عمارة 14',
        dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
        total: 395,
        driver: 'محمود عبد العال',
        driverPhone: '+201001234567',
        receiver: 'سارة منصور',
        receiverPhone: '+201112223334',
        age: const Duration(minutes: 25),
      ),
    };
  } else if (path.endsWith('/confirm-receipt')) {
    // The customer's own confirmation, recorded server-side as an event. The
    // screen reads shipperConfirmedAt back from the job it is given.
    final Map<String, Object?> job = _job(
      id: 'MVZ-2402',
      status: 'completed',
      pickup: 'الزمالك، شارع البرازيل',
      dropoff: 'الشيخ زايد، الحي الأول',
      total: 385,
      driver: 'محمود عبد العال',
      driverPhone: '+201001234567',
      receiver: 'سارة منصور',
      receiverPhone: '+201112223334',
      age: const Duration(days: 3),
    );
    job['shipperConfirmedAt'] = _ago(const Duration(minutes: 2)).toIso8601String();
    job['proof'] = <String, Object?>{
      'id': 'proof_2402',
      'photos': <String>[
        'https://proof.invalid/proof_1.png',
        'https://proof.invalid/proof_2.png',
        'https://proof.invalid/proof_3.png',
      ],
      'capturedAt': _ago(const Duration(days: 3)).toIso8601String(),
      'otpVerified': true,
      'withinGeofence': true,
      'distanceMeters': 84,
    };
    body = <String, Object?>{'job': job};
  } else if (path.endsWith('/cash-collection')) {
    // The driver says he has the money. The job comes back carrying it, which is
    // what the checklist and the submit button read.
    _podCashRecorded = true;
    body = <String, Object?>{
      'replayed': false,
      'amountDue': 395,
      'cash': <String, Object?>{
        'status': 'collected',
        'amount': 395,
        'collectedAmount': 395,
        'confirmedAt': _ago(const Duration(minutes: 1)).toIso8601String(),
        'outstanding': 0,
      },
    };
  } else if (path.endsWith('/me/phone/request')) {
    // The code goes to the new number; nothing dispatches an SMS here and the
    // response says so, which is what the screen reads.
    body = <String, Object?>{
      'requestId': 'otp_phone_change',
      'expiresAt': DateTime.now().toUtc().add(const Duration(minutes: 5)).toIso8601String(),
      'phone': '+201012345678',
      'codeLength': 6,
      'delivery': 'none',
    };
  } else if (path.endsWith('/pod/otp')) {
    body = <String, Object?>{'ok': true};
  } else if (path.endsWith('/dispute') && req.method == 'POST') {
    // The complaint the customer just filed. The server moves the move to
    // 'disputed' and records the category in the event payload; the screen reads
    // the job back, so the fixture returns one in that state.
    final String id = path.split('/jobs/').last.split('/').first;
    final Map<String, Object?> job = _job(
      id: id,
      status: 'disputed',
      pickup: 'الزمالك، شارع البرازيل',
      dropoff: 'الشيخ زايد، الحي الأول',
      total: 385,
      driver: 'محمود عبد العال',
      driverPhone: '+201001234567',
      receiver: 'سارة منصور',
      receiverPhone: '+201112223334',
      age: const Duration(days: 3),
    );
    job['dispute'] = <String, Object?>{
      'reason': 'الكنبة وصلت وفيها خدش كبير في القماش من ناحية اليمين',
      'category': 'damaged',
      'status': 'open',
      'raisedAt': _ago(const Duration(minutes: 4)).toIso8601String(),
    };
    body = <String, Object?>{'job': job};
  } else if (path.endsWith('/pod')) {
    // The proof endpoint answers with the job, and the app reads its figures off
    // it. A bare {'ok': true} made the screen throw on a job that was not there.
    final String id = path.split('/jobs/').last.split('/').first;
    final Map<String, Object?> job = _job(
      id: id,
      status: 'delivered',
      pickup: 'المعادي، شارع 9، عمارة 14',
      dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
      total: 395,
      driver: 'محمود عبد العال',
      driverPhone: '+201001234567',
      receiver: 'سارة منصور',
      receiverPhone: '+201112223334',
      age: const Duration(minutes: 25),
    );
    job['cash'] = <String, Object?>{
      'status': 'collected',
      'amount': 395,
      'collectedAmount': 395,
      'confirmedAt': _ago(const Duration(minutes: 1)).toIso8601String(),
      'outstanding': 0,
    };
    body = <String, Object?>{'job': job};
  } else if (path.endsWith('/condition')) {
    body = <String, Object?>{'ok': true};
  } else if (path.contains('/jobs/')) {
    final String id = path.split('/jobs/').last.split('/').first;
    Map<String, Object?> job;
    if (_shipperStage != null) {
      job = _stageJob(_shipperStage!);
    } else if (id.contains('2402')) {
      job = _job(
        id: 'MVZ-2402',
        status: 'delivered',
        pickup: 'الزمالك، شارع البرازيل',
        dropoff: 'الشيخ زايد، الحي الأول',
        total: 385,
        driver: 'محمود عبد العال',
        driverPhone: '+201001234567',
        receiver: 'سارة منصور',
        receiverPhone: '+201112223334',
        age: const Duration(days: 3),
      );
      // The receipt token is the server's; without one the receipt button must
      // not appear, and this fixture is the one that proves it does when it is.
      job['receiptToken'] = 'rcpt-2402-9f3a';
      job['proof'] = <String, Object?>{
        'id': 'proof_2402',
        'photos': <String>[
          'https://proof.invalid/proof_1.png',
          'https://proof.invalid/proof_2.png',
          'https://proof.invalid/proof_3.png',
        ],
        // The photos are taken at the door, so they are the same instant the
        // move was recorded as delivered - never an hour after it.
        'capturedAt': _ago(const Duration(days: 3)).toIso8601String(),
        'otpVerified': true,
        'withinGeofence': true,
        'distanceMeters': 84,
      };
    } else if (id.contains('2350')) {
      job = <String, Object?>{
        ..._job(
          id: 'MVZ-2350',
          status: 'cancelled',
          pickup: 'المعادي، شارع 9، عمارة 14',
          dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
          total: 420,
          age: const Duration(days: 1),
        ),
        'cancelledAt': _ago(const Duration(hours: 8)).toIso8601String(),
        'cancelReason': 'السواق اتأخر ساعة عن الميعاد وقعدت مستني في الشارع',
        'paymentMethod': 'cod',
        'driverPayout': 42,
      };
    } else if (id.contains('2318')) {
      job = _job(
        id: 'MVZ-2318',
        status: 'delivered',
        pickup: 'مصر الجديدة، الميرغني',
        dropoff: 'التجمع الخامس، البنفسج 3',
        total: 640,
        driver: 'محمود عبد العال',
        driverPhone: '+201001234567',
        receiver: 'سارة منصور',
        receiverPhone: '+201112223334',
        age: const Duration(days: 9),
      );
      job['proof'] = <String, Object?>{
        'id': 'proof_2318',
        'photos': <String>[
          'https://proof.invalid/proof_1.png',
          'https://proof.invalid/proof_2.png',
          'https://proof.invalid/proof_3.png',
        ],
        'capturedAt': _ago(const Duration(days: 9)).toIso8601String(),
        'otpVerified': true,
        'withinGeofence': true,
        'distanceMeters': 120,
      };
      job['rating'] = <String, Object?>{'stars': 5, 'comment': 'سواق محترم وسريع'};
    } else {
      job = _job(
        id: 'MVZ-2481',
        status: _driverStage ?? (_atDropoff ? 'at_dropoff' : 'in_transit'),
        pickup: 'المعادي، شارع 9، عمارة 14',
        dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
        total: 395,
        driver: 'محمود عبد العال',
        driverPhone: '+201001234567',
        receiver: 'سارة منصور',
        receiverPhone: '+201112223334',
        age: const Duration(minutes: 25),
      );
      job['events'] = <Map<String, Object?>>[
        <String, Object?>{
          'status': 'in_transit',
          'at': _ago(const Duration(minutes: 25)).toIso8601String(),
          'actorRole': 'driver',
        },
      ];
      if (_podCashRecorded) {
        job['cash'] = <String, Object?>{
          'status': 'collected',
          'amount': 395,
          'collectedAmount': 395,
          'confirmedAt': _ago(const Duration(minutes: 1)).toIso8601String(),
          'outstanding': 0,
        };
      }
    }
    body = <String, Object?>{'job': job};
  } else if (path.endsWith('/auth/otp/request')) {
    body = <String, Object?>{
      'requestId': 'otp_seeded',
      'expiresAt': DateTime.now().toUtc().add(const Duration(minutes: 5)).toIso8601String(),
      'codeLength': 6,
      'delivery': 'none',
    };
  } else if (path.endsWith('/driver/areas')) {
    body = <String, Object?>{
      'all': false,
      'zoneIds': <String>['zn_nasr_city', 'zn_heliopolis'],
      'zones': <Map<String, Object?>>[
        {'id': 'zn_nasr_city', 'name': 'Nasr City', 'nameAr': 'مدينة نصر', 'city': 'Cairo'},
        {'id': 'zn_heliopolis', 'name': 'Heliopolis', 'nameAr': 'مصر الجديدة', 'city': 'Cairo'},
        {'id': 'zn_maadi', 'name': 'Maadi', 'nameAr': 'المعادي', 'city': 'Cairo'},
        {'id': 'zn_zamalek', 'name': 'Zamalek', 'nameAr': 'الزمالك', 'city': 'Cairo'},
        {'id': 'zn_new_cairo', 'name': 'New Cairo', 'nameAr': 'القاهرة الجديدة', 'city': 'Cairo'},
        {'id': 'zn_smouha', 'name': 'Smouha', 'nameAr': 'سموحة', 'city': 'Alexandria'},
      ],
    };
  } else if (path.endsWith('/driver/earnings')) {
    // Today, as the driver's own summary reads it: two moves finished, one of
    // them paid in cash at the door.
    // Two moves today, ten percent each, and the totals add up to the rows: the
    // card on the driver's home prints these totals beside the cash collected,
    // and the earnings tab prints the rows, so a reader can see both at once.
    // The move ids are the driver's own finished work, not the two moves the
    // shipper side shows in progress or just closed.
    body = <String, Object?>{
      'totals': <String, Object?>{'jobs': 2, 'commission': 120, 'payout': 674},
      'jobs': <Object?>[
        <String, Object?>{
          'jobId': 'MVZ-2277',
          'at': _ago(const Duration(hours: 2)).toIso8601String(),
          'gross': 544,
          'commission': 82,
          'payout': 462,
          'paymentMethod': 'cod',
        },
        <String, Object?>{
          'jobId': 'MVZ-2290',
          'at': _ago(const Duration(hours: 5)).toIso8601String(),
          'gross': 250,
          'commission': 38,
          'payout': 212,
          'paymentMethod': 'online',
        },
      ],
    };
  } else if (path.endsWith('/driver/wallet')) {
    body = <String, Object?>{
      // 212 settled to the wallet, minus the 100 withdrawn.
      'balance': 112,
      'pendingPayout': 0,
      'commissionOwed': 82,
      // The server's own default (MOVZI_COMMISSION_CAP_EGP); a driver over this
      // balance stops receiving jobs, so the number on screen decides eligibility.
      'commissionCap': 2000,
      'entries': <Map<String, Object?>>[
        // The cash move at the door: the fare is in his hand, and the commission
        // on it is a debt that comes off the next payout.
        <String, Object?>{
          'id': 'we_1',
          'kind': 'payout',
          'amount': 462,
          'channel': 'cash',
          'status': 'settled',
          'at': _ago(const Duration(hours: 2)).toIso8601String(),
          'jobId': 'MVZ-2277',
          'label': 'أجر نقل كاش',
        },
        <String, Object?>{
          'id': 'we_2',
          'kind': 'cash_commission_owed',
          'amount': 82,
          'channel': 'cash',
          'status': 'pending',
          'at': _ago(const Duration(hours: 2)).toIso8601String(),
          'jobId': 'MVZ-2277',
          'label': 'عمولة نقل كاش',
        },
        // A withdrawal ops recorded: money leaving the wallet, so a debit.
        <String, Object?>{
          'id': 'we_3',
          'kind': 'payout_withdrawal',
          'amount': 100,
          'channel': 'wallet',
          'status': 'settled',
          'at': _ago(const Duration(days: 2)).toIso8601String(),
          'label': 'تحويل على فودافون كاش',
        },
        // The online move: its fare reached the wallet, which is where the
        // balance below comes from.
        <String, Object?>{
          'id': 'we_4',
          'kind': 'payout',
          'amount': 212,
          'channel': 'wallet',
          'status': 'settled',
          'at': _ago(const Duration(days: 3)).toIso8601String(),
          'jobId': 'MVZ-2290',
          'label': 'أجر نقل أونلاين',
        },
      ],
    };
  } else if (path.endsWith('/driver/profile')) {
    body = <String, Object?>{
      'profile': <String, Object?>{
        'id': 'drv_1',
        'name': 'محمود عبد العال',
        'phone': '+201001234567',
        'ratingAvg': 4.8,
        'jobsCompleted': 128,
        'vehicleCode': 'pickup',
        'status': 'approved',
        'kycStatus': 'approved',
        'kyc': 'approved',
        'plate': 'ط ن ص 4821',
        'approved': true,
        'available': !_driverOffline,
      },
    };
  } else if (path.endsWith('/driver/payouts')) {
    body = <String, Object?>{
      'balance': 112,
      'available': 112,
      'reserved': 0,
      'canRequest': true,
      'payoutAvailable': true,
      'terms': <String, Object?>{
        // The server's own floor (PAYOUT_TERMS.minAmount).
        'minAmount': 100,
        'fee': 0,
        'channels': <String>['instapay', 'wallet', 'bank'],
      },
      'requests': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'pay_1',
          'amount': 100,
          'channel': 'wallet',
          'status': 'pending',
          // The field the API actually sends. It used to say createdAt, so the
          // model fell back to the wall clock and the row read "requested just
          // now" on every run, at whatever time the suite happened to start.
          'requestedAt': _ago(const Duration(days: 1)).toIso8601String(),
        },
      ],
    };
  } else if (path.endsWith('/ops/kyc')) {
    body = <String, Object?>{
      'queue': <Map<String, Object?>>[
        <String, Object?>{
          'driverId': 'drv_2',
          'submissionId': 'demo_complete',
          'name': 'كريم السيد',
          'phone': '+201122334455',
          'vehicleCode': 'van',
          'plate': 'ر ن ب 7364',
          'submittedAt': _ago(const Duration(hours: 5)).toIso8601String(),
          'status': 'submitted',
          'documents': <String, Object?>{
            for (final String paper in <String>[
              'idFront',
              'idBack',
              'licence',
              'vehicleRegistration',
              'vehiclePhoto',
            ])
              paper: '/media/kyc/$paper.png',
          },
          // A fresh submission has no prior per-paper decisions.
          'documentsState': null,
        },
        <String, Object?>{
          'driverId': 'drv_3',
          'submissionId': 'demo_incomplete',
          'name': 'أيمن فتحي',
          'phone': '+201555667788',
          'vehicleCode': 'pickup',
          'plate': 'ط ص ع 1182',
          'submittedAt': _ago(const Duration(days: 1)).toIso8601String(),
          'status': 'submitted',
        },
      ],
      'page': 1,
      'pageSize': 20,
      'total': 3,
      'pages': 1,
      'hasMore': false,
    };
  } else if (path.endsWith('/ops/disputes')) {
    body = <String, Object?>{
      'counts': <String, Object?>{'all': 1, 'mine': 0, 'unassigned': 1, 'open': 1},
      'disputes': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'dsp_1',
          'jobId': 'MVZ-2388',
          // The move's own state, which the case screen shows: a complaint exists
          // because the move went to 'disputed', so that is what the fixture says.
          'status': 'disputed',
          'open': true,
          'pickup': 'المعادي',
          'dropoff': 'مدينة نصر',
          'reason': 'الدولاب وصل مشروخ من الجنب والرجل مكسورة، والسواق مش راضي يرد على التليفون.',
          'reference': 'CMP-1024',
          'shipmentReference': 'MVZ-2388',
          // Nobody has picked this one up yet: the desk reads that as a fact, not as
          // an empty cell.
          'assignment': null,
          'infoRequest': null,
          'amount': 420,
          'shipper': 'حسن أشرف',
          'driver': 'محمود عبد العال',
          'photos': <String>['/media/ops/complaint.png'],
          'raisedAt': _ago(const Duration(days: 1)).toIso8601String(),
          // The evidence a reviewer compares: the goods at pickup, at the door,
          // the signature, and the two facts a signature does not prove.
          'evidence': <String, Object?>{
            'beforeLoading': <String, Object?>{
              'captured': true,
              'at': _ago(const Duration(days: 2)).toIso8601String(),
              'photos': <String>['/media/ops/before.png'],
            },
            'afterDelivery': <String, Object?>{
              'captured': true,
              'at': _ago(const Duration(days: 1, hours: 2)).toIso8601String(),
              'photos': <String>['/media/ops/after.png'],
            },
            'signature': '/media/ops/signature.png',
            'codeVerified': true,
            'cash': <String, Object?>{
              'status': 'collected',
              'amount': 420,
              'collectedAmount': 420,
              'confirmedAt': _ago(const Duration(days: 1, hours: 2)).toIso8601String(),
            },
          },
          'timeline': <Map<String, Object?>>[
            <String, Object?>{
              'type': 'created',
              'at': _ago(const Duration(days: 3)).toIso8601String(),
              'actorRole': 'shipper',
            },
            <String, Object?>{
              'type': 'accepted',
              'at': _ago(const Duration(days: 2, hours: 6)).toIso8601String(),
              'actorRole': 'driver',
            },
            <String, Object?>{
              'type': 'pod_otp_verified',
              'at': _ago(const Duration(days: 1, hours: 2)).toIso8601String(),
              'actorRole': 'driver',
            },
            <String, Object?>{
              'type': 'delivered',
              'at': _ago(const Duration(days: 1, hours: 2)).toIso8601String(),
              'actorRole': 'driver',
            },
            <String, Object?>{
              'type': 'dispute_raised',
              'at': _ago(const Duration(days: 1)).toIso8601String(),
              'actorRole': 'shipper',
            },
          ],
        },
      ],
      'page': 1,
      'pageSize': 20,
      'total': 1,
      'pages': 1,
      'hasMore': false,
    };
  } else if (path.endsWith('/ops/appeals')) {
    body = <String, Object?>{
      'appeals': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'apl_1',
          'jobId': 'MVZ-2388',
          'status': 'open',
          'reason': 'الدولاب كان متغلف صح وصور التسليم بتورّد إن الخدش كان موجود قبل الاستلام، مش بعد الحركة.',
          'shipper': 'حسن أشرف',
          'shipperPhone': '+201120493443',
          'amount': 420,
          'evidence': <String>[],
          'createdAt': _ago(const Duration(hours: 6)).toIso8601String(),
          'original': <String, Object?>{
            'outcome': 'driver',
            'note': 'الصور بتوضّح الخدش وقت التسليم، والتعويض على السواق.',
            'decidedAt': _ago(const Duration(days: 1)).toIso8601String(),
            'decidedBy': 'ops_1',
          },
        },
        <String, Object?>{
          'id': 'apl_2',
          'jobId': 'MVZ-2361',
          'status': 'open',
          'reason': 'المرتجع اتسجّل بعد ما الاستلام خلص، ومحدش بلّغني.',
          'shipper': 'منى سعيد',
          'amount': 395,
          'evidence': <String>[],
          'createdAt': _ago(const Duration(hours: 20)).toIso8601String(),
          'original': <String, Object?>{
            'outcome': 'shipper',
            'note': 'المرتجح مرفوض، الأوراق مالهاش علاقة بالنقلة.',
            'decidedAt': _ago(const Duration(days: 2)).toIso8601String(),
            'decidedBy': 'ops_2',
          },
        },
      ],
      'page': 1,
      'pageSize': 20,
      'total': 2,
      'pages': 1,
      'hasMore': false,
    };
  } else if (path.contains('/ops/returns/')) {
    // The case behind the row. It used to fall through to an empty object, so the
    // detail screen rendered its own defaults: "cancelled before loading, so there
    // is no return" - on the row that says a return is waiting. One move cannot be
    // both, and the numbers here are the server's own rule for a cancellation after
    // loading: the customer pays the move's total (395), the driver keeps his full
    // share (336) and MOVZI takes its commission (59).
    body = <String, Object?>{
      'id': 'MVZ-2364',
      'driverName': 'محمود عبد العال',
      'driverPhone': '+201001234567',
      'pickupAddress': 'المعادي، شارع 9، عمارة 14',
      'dropoffAddress': 'مدينة نصر، عباس العقاد، برج النخيل',
      'pickedUpAt': _ago(const Duration(hours: 9)).toIso8601String(),
      'cancelledAt': _ago(const Duration(hours: 8)).toIso8601String(),
      'charge': 395,
      'compensation': 336,
      'compensationStatus': 'owed',
      'platformFee': 59,
      'payout': 336,
      'total': 395,
      'open': true,
    };
  } else if (path.endsWith('/ops/returns')) {
    body = <String, Object?>{
      'returns': <Map<String, Object?>>[
        <String, Object?>{
          // Its own move, not MVZ-2391: that one is the customer's complaint about a
          // wardrobe that arrived damaged, and a move cannot be delivered and
          // cancelled with goods to return at the same time.
          'id': 'MVZ-2364',
          'jobId': 'MVZ-2364',
          'driverName': 'محمود عبد العال',
          'driverPhone': '+201001234567',
          'pickupAddress': 'المعادي، شارع 9، عمارة 14',
          'dropoffAddress': 'مدينة نصر، عباس العقاد، برج النخيل',
          'pickedUpAt': _ago(const Duration(hours: 9)).toIso8601String(),
          'cancelledAt': _ago(const Duration(hours: 8)).toIso8601String(),
          // 395 EGP, of which the driver's share is 336 and the commission 59 - the
          // same rule every other screen reads. The board used to carry a 64,000 EGP
          // move beside a 395 EGP one, and no reader could tell they were one system.
          'charge': 395,
          'compensation': 336,
          'compensationStatus': 'owed',
          'platformFee': 59,
          'payout': 336,
          'total': 395,
        },
      ],
      'counts': <String, Object?>{'open': 1, 'closed': 0},
      'page': 1,
      'pageSize': 20,
      'total': 1,
      'pages': 1,
      'hasMore': false,
    };
  } else if (path.endsWith('/quotes')) {
    body = <String, Object?>{
      'quoteId': 'q_seeded_2481',
      'expiresAt': _ago(const Duration(minutes: -15)).toIso8601String(),
      'distanceKm': 18.4,
      'vehicle': <String, Object?>{
        'code': 'V1',
        'name': 'Quarter truck',
        'nameAr': 'ربع نقل',
      },
      // The same arithmetic the server does for a ربع نقل: 120 base, 9.5 EGP a
      // kilometre over 18.4 km, 100 for the loading hand. The old fixture said
      // 32,000 base and 6,000 loading, which is how a 395 pound move appeared on
      // screen as 56,400 - the app was rendering the fixture faithfully.
      'lineItems': <Map<String, Object?>>[
        <String, Object?>{'label': 'Base fare', 'labelAr': 'أجرة أساسية', 'amount': 120, 'kind': 'base'},
        <String, Object?>{'label': 'Distance', 'labelAr': 'المسافة ١٨٫٤ كم', 'amount': 175, 'kind': 'distance'},
        <String, Object?>{'label': 'Loading', 'labelAr': 'مساعد تحميل', 'amount': 100, 'kind': 'loading'},
      ],
      'subtotal': 395,
      'total': 395,
      'commission': 59,
      'driverPayout': 336,
      'alternatives': <Map<String, Object?>>[],
      'estimate': <String, Object?>{'volumeM3': 2.4, 'weightKg': 180},
    };
  } else if (path.endsWith('/zones')) {
    body = <Map<String, Object?>>[
      <String, Object?>{'id': 'z1', 'name': 'Maadi', 'nameAr': 'المعادي'},
      <String, Object?>{'id': 'z2', 'name': 'Nasr City', 'nameAr': 'مدينة نصر'},
    ];
  } else {
    body = <String, Object?>{};
  }

  return http.Response(
    jsonEncode(body),
    200,
    headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> _faces() async {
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
  await load('MaterialIcons', <String>[
    '${resolveFlutterRoot()}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

/// Boots the real app with a session already stored, so the account's role
/// decides the surface exactly as it does on a phone.
/// The clock every shot is taken at: today, 07:12 in Cairo. Fixed rather than
/// live so the times printed on a screen are the same in the run that writes a
/// golden and the run that checks it, and close enough to the real clock that
/// the booking flow still sees a future slot.
final DateTime _fixedNow = DateTime.now().toUtc().copyWith(
    hour: 5, minute: 12, second: 0, millisecond: 0, microsecond: 0);

// Use the real quote parser, controller and price screen with a deterministic
// API response. Server tests cover load matching and the distance tariff.
http.Response _fleetQuote(VehicleClassInfo vehicle) {
  const km = 20;
  final distance = (vehicle.perKm * km).round();
  final total = vehicle.baseFare + distance;
  final fee = (total * 0.15).round();
  final tricycle = vehicle.code == 'V0';
  return http.Response(
    jsonEncode({
      'quoteId': 'fleet-${vehicle.code}',
      'expiresAt': _ago(const Duration(minutes: -15)).toIso8601String(),
      'distanceKm': km,
      'vehicle': {'code': vehicle.code, 'name': vehicle.englishName, 'nameAr': vehicle.arabicName},
      'lineItems': [
        {'code': 'base', 'label': 'Base fare', 'labelAr': 'أجرة الأساس', 'amount': vehicle.baseFare},
        {'code': 'distance', 'label': 'Distance', 'labelAr': 'المسافة', 'amount': distance},
      ],
      'estimate': {'volumeM3': tricycle ? 0.27 : 3.6, 'weightKg': tricycle ? 36 : 450},
      'subtotal': total, 'total': total, 'commission': fee, 'driverPayout': total - fee,
      'alternatives': [
        for (final other in VehicleCatalog.all.skip(VehicleCatalog.all.indexOf(vehicle) + 1))
          {'vehicleCode': other.code, 'total': other.baseFare + (other.perKm * km).round()},
      ],
    }),
    200, headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<void> _boot(WidgetTester tester,
    {VehicleClassInfo? fleetVehicle,
    String role = 'shipper',
    bool signedIn = true,
    String locale = 'ar',
    Size size = const Size(390, 844),
    bool empty = false}) async {
  // No network here, so the map draws flat squares instead of fetching street
  // tiles - otherwise every tile logs a load error into the test output.
  // The product guard reads a compile-time constant, and this suite renders
  // every product from one binary: the driver's screens are the driver build's
  // screens, so the override says which build is being rendered.
  Product.debugOverride = role == 'driver' ? MovziProduct.driver : MovziProduct.customer;
  addTearDown(() => Product.debugOverride = null);
  TrackingMap.useFlatTiles();
  // No tiles in this environment, so the map renders the app's own fallback
  // instead of a grey rectangle with pins on it.
  TrackingMap.debugOffline = true;
  addTearDown(() {
    TrackingMap.debugOffline = false;
    TrackingMap.debugTileProvider = null;
  });
  _emptyShipper = empty;
  addTearDown(() => _emptyShipper = false);
  // The formatter reads this instant, and the fixtures age themselves from the
  // same one, so a relative label is exactly the duration the fixture asked for
  // in every run: "من 6 دقايق" was 7 minutes old by the time the next run
  // checked the golden it had just written.
  CairoDate.pinnedNow = _fixedNow;
  addTearDown(() => CairoDate.pinnedNow = null);
  // Every render boots a fresh app. The image cache is process-wide, so without
  // this a failed map tile from an earlier test was still in the cache when a
  // later screen asked for the same tile: the failure was replayed into that
  // screen's map, which then painted the library's error tile - the red and
  // yellow block. Clearing here is what keeps each render its own. The proof
  // photos are put back into the cache by _cachePapers during the boot.
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  _role = role;
  final Map<String, Object?> user = _user(role, role == 'driver' ? 'محمود عبد العال' : 'حسن أشرف', _phone);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'movzi.settings.locale': locale,
    if (_seededAddresses)
      'movzi.addresses.saved': jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'text': '١٢ شارع عباس العقاد، برج النور',
          'zoneId': 'z2',
          'zoneName': 'مدينة نصر',
          'lastUsed': _ago(const Duration(days: 2)).toIso8601String(),
        },
        <String, Object?>{
          'text': '٧ شارع ٢٧، الدور الثالث',
          'zoneId': 'z1',
          'zoneName': 'المعادي',
          'lastUsed': _ago(const Duration(days: 9)).toIso8601String(),
        },
      ]),
    if (signedIn) 'movzi.session.token': 'seeded-token',
    if (signedIn) 'movzi.session.user': jsonEncode(user),
  });
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      locationServiceProvider.overrideWithValue(const _SeededLocation()),
      apiClientProvider.overrideWithValue(ApiClient(
        baseUrl: 'http://seeded.invalid/api/v1',
        token: () => 'seeded-token',
        httpClient: MockClient((req) {
          if (fleetVehicle != null && req.url.path.endsWith('/quotes')) {
            return Future.value(_fleetQuote(fleetVehicle));
          }
          return _seed(req);
        }),
      )),
    ],
    child: const MovziApp(),
  ));
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    for (final String f in <String>['assets/brand/mark_dark.png', 'assets/brand/mark.png']) {
      await precacheImage(AssetImage(f), tester.element(find.byType(MovziApp)));
    }
  });
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _openReview(WidgetTester tester, {bool complete = true}) async {
  final l = AppLocalizations.of(tester.element(find.byType(OpsKycTab)));
  final buttons = find.text(l.opsReviewRequest);
  expect(buttons, findsNWidgets(2));
  final button = complete ? buttons.first : buttons.last;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  final review = tester.widget<OpsReviewScreen>(find.byType(OpsReviewScreen));
  expect(review.submission.driverId, complete ? 'drv_2' : 'drv_3');
  expect(review.submission.documents.values.whereType<String>().length,
      complete ? 5 : 0);
  expect(find.text(l.opsPaperMissing), complete ? findsNothing : findsWidgets);
}

/// The review screen fetches each paper through an Image.network. These renders
/// run with no network, so the fixture images are put in the image cache under
/// the URLs the seeded submission names: the papers then load the way they do in
/// the app, and the approval is the reviewer's to give.
Future<void> _cachePapers(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final String origin in <String>['http://seeded.invalid', 'http://seeded.invalid/api/v1']) {
      // Synthetic, clearly marked samples only. Never cache cargo photos as IDs.
      for (final String paper in <String>[
        'idFront',
        'idBack',
        'licence',
        'vehicleRegistration',
        'vehiclePhoto',
      ]) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawColor(const Color(0xffe5f1ea), ui.BlendMode.src);
        final label = const <String, String>{
          'idFront': 'ID FRONT',
          'idBack': 'ID BACK',
          'licence': 'LICENCE',
          'vehicleRegistration': 'REGISTRATION',
          'vehiclePhoto': 'VEHICLE',
        }[paper]!;
        final painter = TextPainter(
          text: TextSpan(
            text: 'DEMO\n$label',
            style: const TextStyle(fontSize: 23, color: Color(0xff083f32)),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(minWidth: 264, maxWidth: 264);
        painter.paint(canvas, Offset(0, (192 - painter.height) / 2));
        painter.dispose();
        final picture = recorder.endRecording();
        final sample = await picture.toImage(264, 192);
        picture.dispose();
        final NetworkImage provider = NetworkImage('$origin/media/kyc/$paper.png');
        PaintingBinding.instance.imageCache.putIfAbsent(
          provider,
          () => OneFrameImageStreamCompleter(
            Future<ImageInfo>.value(ImageInfo(image: sample)),
          ),
        );
      }
      // The complaint case compares these four: the goods at pickup, at the door,
      // the signature, and the customer's own photo.
      for (final (String name, String file) in <(String, String)>[
        ('before', 'test/fixtures/proof_1.png'),
        ('after', 'test/fixtures/proof_2.png'),
        // Each slot gets its own file so a repeat in the render can only mean the
        // app is reading the wrong field, never that the harness reused a photo.
        ('signature', 'test/fixtures/signature_sample.png'),
        ('complaint', 'test/fixtures/proof_3.png'),
      ]) {
        final ui.Codec codec =
            await ui.instantiateImageCodec(File(file).readAsBytesSync());
        final ui.FrameInfo frame = await codec.getNextFrame();
        final NetworkImage provider = NetworkImage('$origin/media/ops/$name.png');
        PaintingBinding.instance.imageCache.putIfAbsent(
          provider,
          () => OneFrameImageStreamCompleter(
            Future<ImageInfo>.value(ImageInfo(image: frame.image)),
          ),
        );
      }
    }
  });
}

/// The booking flow's action names the next step now instead of saying «التالي»
/// on all four, so the walk taps whichever label this step wears.
Future<bool> _tapNext(WidgetTester tester) async {
  for (final String label in <String>[
    'متابعة للعناوين',
    'اختار الميعاد',
    'اعرف السعر',
    'راجع الحجز',
    'احسب التكلفة',
    'التالي',
    'كمّل للتوقيع',
    'Continue to signature',
    'Continue to addresses',
    'Choose the time',
    'See the price',
    'Review the booking',
  ]) {
    final Finder f = find.text(label);
    if (f.evaluate().isNotEmpty) {
      await tester.tap(f.last);
      await tester.pumpAndSettle();
      return true;
    }
  }
  return false;
}

/// Walks a list down until one of [labels] is built and on screen, then taps it.
///
/// A fixed drag distance breaks the moment anything above the control grows,
/// which is what the delivery-code card did to this file twice. This looks for
/// the control on every step and stops when it finds it, so a layout change
/// moves the walk instead of breaking it. Several labels because a button's
/// words depend on the job's state: «راجع إثبات التسليم», «قيّم السائق» and
/// «تأكيد الاستلام» are the same button in three states.
/// Scrolls the page until the first of [labels] is built, then brings it into
/// the viewport - the walking half of [_scrollToAndTap], for a shot rather than
/// a tap. Returns whether it found one.
/// Picks a zone from the picker sheet: open it, wait for the zone to be built,
/// tap it, wait for the sheet to close.
///
/// A pumpAndSettle after opening was not enough. The sheet animates in, and in
/// a run where other tests had already run it arrived a frame after the settle
/// had finished - the tap found nothing and the walk died on a sheet that was
/// one frame from being there. Waiting for the thing you are about to tap, the
/// same rule the scroll helper follows, is what makes this reliable.
/// Puts the page back at the top and drops focus, so a shot taken after the
/// walk typed into a field shows the step from its first line rather than from
/// wherever the focus scrolled it to. Typing in a field scrolls the page, and a
/// screenshot of a scrolled page with its intro half under the header reads as
/// a broken layout.
Future<void> _scrollTop(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  for (int i = 0; i < 6; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();
  }
}

Future<void> _pickZone(WidgetTester tester, String openLabel, String zone) async {
  await tester.tap(find.text(openLabel).first);
  for (int i = 0; i < 30 && find.text(zone).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(zone), findsWidgets,
      reason: 'the "$openLabel" sheet never showed "$zone"');
  // Built is not the same as arrived: let the sheet finish sliding in before
  // tapping a row inside it, or the tap lands on the scrim and the sheet just
  // sits there while the walk carries on without a delivery zone.
  await tester.pumpAndSettle();
  final Finder row = find.text(zone).last;
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
  expect(find.text(openLabel), findsNothing,
      reason: 'the "$openLabel" sheet is still open after picking "$zone"');
}

Future<bool> _scrollToAndTap(WidgetTester tester, List<String> labels,
    {int steps = 20, double step = 200}) async {
  for (int i = 0; i < steps; i++) {
    for (final String label in labels) {
      final Finder f = find.text(label);
      if (f.evaluate().isNotEmpty) {
        // Built is not the same as on screen: a lazy list builds a little past
        // the viewport, and tapping there does nothing. Bring it in first.
        await tester.ensureVisible(f.last);
        await tester.pumpAndSettle();
        await tester.tap(f.last);
        await tester.pumpAndSettle();
        return true;
      }
    }
    // The page's own scrollable, not the first ListView: a card can contain a
    // horizontal list (the proof thumbnails do), and dragging that sideways
    // scrolls the photographs instead of the page.
    final scrollers = find.byWidgetPredicate((widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down)
        .hitTestable();
    if (scrollers.evaluate().isEmpty) return false;
    final state = tester.state<ScrollableState>(scrollers.first);
    final position = state.position;
    if (position.extentAfter <= 0) return false;
    position.jumpTo(math.min(position.pixels + step, position.maxScrollExtent));
    await tester.pumpAndSettle();
  }
  return false;
}

/// Taps the first of [labels] that is on screen, and reports whether one was.
/// Renders for the English side have to drive the same screens by different
/// words, and a label that moved should make the shot fail rather than silently
/// photograph the wrong page.
Future<bool> _tapAny(WidgetTester tester, List<String> labels) async {
  for (final String label in labels) {
    final Finder f = find.text(label);
    if (f.evaluate().isNotEmpty) {
      await tester.tap(f.last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return true;
    }
  }
  return false;
}

/// A driver with a live move lands on that move, not on the tabs. This backs
/// out to the shell so the other tabs can be photographed.
Future<void> _leaveActiveJob(WidgetTester tester) async {
  if (find.byType(BackButton).evaluate().isNotEmpty) {
    await tester.tap(find.byType(BackButton).last);
  } else if (find.byIcon(Icons.arrow_forward_rounded).evaluate().isNotEmpty) {
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded).last);
  }
  await tester.pumpAndSettle();
}

/// The proof photos come from the server, behind the API's auth, so a render
/// with no network falls back to the app's "photo missing" icon. This serves
/// real image bytes to the image loader for the seeded proof URLs only; every
/// other host still fails, which is what keeps the map tiles blank.
class _SeededLocation extends LocationService {
  const _SeededLocation();

  @override
  Future<LocationPermissionState> ensurePermission() async =>
      LocationPermissionState.granted;

  @override
  Future<LocationFix?> current() async =>
      LocationFix(lat: 30.0185, lng: 31.2740, at: DateTime.now().toUtc());
}

class _ProofHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient();
}

class _FakeClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeRequest(url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async => _FakeRequest(url);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  @override
  ContentType? contentType = ContentType('image', 'png');

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.uri);

  @override
  final Uri uri;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeResponse(uri);

  @override
  Future<HttpClientResponse> get done async => _FakeResponse(uri);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends StreamView<List<int>> implements HttpClientResponse {
  _FakeResponse(this.uri) : super(Stream<List<int>>.value(_bytesFor(uri)));

  final Uri uri;

  static List<int> _bytesFor(Uri uri) {
    if (uri.host != 'proof.invalid') return <int>[];
    final int n = uri.path.contains('2') ? 2 : (uri.path.contains('3') ? 3 : 1);
    return File('test/fixtures/proof_$n.png').readAsBytesSync();
  }

  @override
  int get statusCode => uri.host == 'proof.invalid' ? 200 : 404;

  @override
  int get contentLength => _bytesFor(uri).length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = _ProofHttpOverrides();
    await _faces();
  });

  /// Shoots the app root, which is the rule: a screen is shown as the app
  /// renders it, with a seeded session and the real transport. [of] is for the
  /// one case where the flow cannot be walked to the state - the delivery
  /// receipt, whose submit waits on real file IO the fake clock never finishes -
  /// and it is always named in the test that uses it.
  Future<void> shot(WidgetTester tester, String name, {Finder? of}) async {
    // Let anything still in flight over the fake network finish, then pump the
    // frames it caused. Without this the map tiles' failed requests were still
    // pending when the shutter fell, and whether the card had already swapped to
    // its "tiles did not load" state depended on which test ran before it.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ErrorWidget), findsNothing, reason: name);
    await expectLater(of ?? find.byType(MovziApp), matchesGoldenFile('goldens/screens/$name.png'));
  }

  testWidgets('01 auth phone', (WidgetTester tester) async {
    await _boot(tester, signedIn: false);
    await shot(tester, '01_auth_phone');
  });

  testWidgets('02 auth code', (WidgetTester tester) async {
    await _boot(tester, signedIn: false);
    await tester.enterText(find.byType(TextField).first, '01012345678');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابعت كود التحقق').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '02_auth_code');
  });

  testWidgets('03 shipper home', (WidgetTester tester) async {
    await _boot(tester);
    await shot(tester, '03_shipper_home');
  });

  testWidgets('04 shipper history', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '04_shipper_history');
  });

  testWidgets('05 shipper payments', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('مدفوعاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '05_shipper_payments');
  });

  for (final vehicle in [VehicleCatalog.tricycle, VehicleCatalog.dabbaba]) {
    final small = vehicle.code == 'V0';
    final slug = small ? 'tricycle' : 'dabbaba';
    testWidgets('fleet booking $slug', (tester) async {
      await _boot(tester, fleetVehicle: vehicle);
      await tester.tap(find.text('حجز نقلة').last);
      await tester.pumpAndSettle();
      final flow = tester.element(find.byType(RequestFlowScreen));
      final container = ProviderScope.containerOf(flow, listen: false);
      final controller = container.read(requestFlowProvider.notifier);
      controller.addItem(QuoteItemDraft(
        category: small ? 'cartons' : 'stock', quantity: small ? 3 : 30,
      ));
      controller.setPickup(Zone.fromJson({'id': 'z1', 'name': 'Maadi', 'nameAr': 'المعادي'}), 'شارع 9');
      controller.setDropoff(Zone.fromJson({'id': 'z2', 'name': 'Nasr City', 'nameAr': 'مدينة نصر'}), 'عباس العقاد');
      final pending = controller.requestQuote();
      await tester.pumpAndSettle();
      expect(await pending, isTrue);
      await tester.pumpAndSettle();
      expect(container.read(requestFlowProvider).effectiveVehicleCode, vehicle.code);
      expect(find.text(vehicle.arabicName).hitTestable(), findsWidgets);
      final icon = find.descendant(
        of: find.byType(TruckLoadBar),
        matching: find.byWidgetPredicate(
          (w) => w is VehicleClassIcon && w.code == vehicle.code,
        ),
      );
      expect(icon, findsOneWidget);
      expect(tester.getSize(icon), const Size.square(88));
      expect(find.textContaining(small ? '185' : '370'), findsWidgets);
      await shot(tester, 'fleet_booking_$slug');
    });

    testWidgets('fleet driver $slug', (tester) async {
      await _boot(tester, role: 'driver');
      await _leaveActiveJob(tester);
      // Accepted identity documents let us reach stage two without a camera.
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      unawaited(nav.push<void>(MaterialPageRoute<void>(
        builder: (_) => const KycScreen(profile: DriverProfile(
          id: 'drv_fleet', kycStatus: KycStatus.pendingKyc,
          paperUrls: {'id_front': 'front', 'id_back': 'back', 'licence': 'licence'},
        )),
      )));
      await tester.pumpAndSettle();
      final kyc = find.byType(KycScreen);
      final l10n = AppLocalizations.of(tester.element(kyc));
      await tester.tap(find.descendant(of: kyc, matching: find.text(l10n.kycNext)));
      await tester.pumpAndSettle();
      final tile = find.byKey(ValueKey<String>('kyc-class-${vehicle.code}'));
      final scroll = find.descendant(of: kyc, matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(tile, 180, scrollable: scroll);
      await Scrollable.ensureVisible(tester.element(tile), alignment: small ? 0.22 : 0.46);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.descendant(of: tile, matching: find.byIcon(Icons.radio_button_checked_rounded)), findsOneWidget);
      expect(find.text(vehicle.arabicName).hitTestable(), findsOneWidget);
      await shot(tester, 'fleet_driver_$slug');
    });
  }

  testWidgets('07 request step what', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حجز نقلة').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '07_request_what');
    // The grid replaced the add button: the customer points at a thing, and the
    // sheet asks the one question that thing needs.
    await tester.tap(find.text('أثاث').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('كنبة').last);
    await tester.pumpAndSettle();
    await shot(tester, '107_request_what_sheet');
    await tester.tap(find.text('إضافة للحمولة').last);
    await tester.pumpAndSettle();
    await shot(tester, '108_request_what_items');
    await _tapNext(tester);
    await tester.pumpAndSettle();

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _pickZone(tester, 'اختار منطقة التحميل', 'المعادي');
    await _pickZone(tester, 'اختار منطقة التسليم', 'مدينة نصر');
    await tester.enterText(find.byType(TextField).at(0), '٧ شارع ٢٧، المعادي');
    await tester.pumpAndSettle();
    // The floor is chosen, not typed: the selector is the one place a floor is
    // stated, and the address above it stays the street (Hassan, section 12).
    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الدور 3').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '١٢ شارع عباس العقاد، مدينة نصر، برج النور');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _scrollTop(tester);
    await shot(tester, '08_request_where');
    await _tapNext(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '09_request_when');
    await _tapNext(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The confirm bar carries the step's own words, and _tapNext already knows
    // several of them: on some runs it has taken this step too, and a hard tap
    // on «احسب التكلفة» then finds nothing. Take it only if it is still there,
    // and then insist on being on the confirm step before photographing it.
    if (find.text('احسب التكلفة').evaluate().isNotEmpty) {
      await tester.tap(find.text('احسب التكلفة').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('راجع الحجز').evaluate(), isNotEmpty,
        reason: 'the walk never reached the confirm step');
    await shot(tester, '10_request_confirm');
    await tester.tap(find.text('راجع الحجز').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '11_request_review');
    for (final Element e in find.byType(Text).evaluate()) {
      final Text t = e.widget as Text;
      if ((t.data ?? '').isNotEmpty) debugPrint('T5: ${t.data}');
    }
  });

  testWidgets('tracking map renders pickup, dropoff and driver independently',
      (WidgetTester tester) async {
    TrackingMap.debugOffline = false;
    TrackingMap.useFlatTiles();
    addTearDown(() => TrackingMap.debugTileProvider = null);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: TrackingMap(
          track: <JobLocation>[],
          pickup: LatLng(29.96, 31.25),
          dropoff: LatLng(30.06, 31.33),
          driverPosition: LatLng(30.01, 31.29),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (final icon in <IconData>[
      Icons.trip_origin_rounded, Icons.place_rounded, Icons.local_shipping_rounded,
    ]) {
      final pin = find.byIcon(icon);
      expect(pin, findsOneWidget);
      expect(tester.getRect(find.byType(TrackingMap)).contains(tester.getCenter(pin)), isTrue);
    }
    expect(find.byIcon(Icons.cloud_off_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('12 shipper tracking', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('تابع النقلة').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(AppLocalizations.of(tester.element(find.byType(TrackingMap).last)).mapUnavailable),
        findsWidgets);
    await shot(tester, '12_shipper_tracking');
  });

  // The tracking screen is one screen with twelve states, and the spec names all
  // twelve. Each render is the real app root with a seeded session and the move
  // at that stage, reached the way a customer reaches it: the moves list, then
  // the card. The timeline is the server's own chain, so a move that is in
  // transit never shows a step it has not reached.
  for (final (String slug, String key) in const <(String, String)>[
    ('01_searching', 'requested'),
    ('02_assigned', 'assigned'),
    ('03_heading_to_pickup', 'en_route_pickup'),
    ('04_at_pickup', 'at_pickup'),
    ('05_loaded', 'loaded'),
    ('06_in_transit', 'in_transit'),
    ('07_at_dropoff', 'at_dropoff'),
    ('08_verification', 'delivered'),
    ('09_completed', 'completed'),
    ('10_cancelled', 'cancelled'),
    ('11_disputed', 'disputed'),
    ('12_return', 'cancelled_after'),
  ]) {
    testWidgets('tracking state $slug', (WidgetTester tester) async {
      _shipperStage = key;
      addTearDown(() => _shipperStage = null);
      await _boot(tester);
      await tester.tap(find.text('نقلاتي').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining('المعادي').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, '120_track_$slug');
    });
  }

  testWidgets('13 delivery confirmation', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('الزمالك').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '13_tracking_delivered');
    // Found, not guessed: a fixed drag breaks the moment anything above it grows,
    // which is exactly what the delivery-code card did. scrollUntilVisible walks
    // the scrollable until the control is built and on screen.
    // A delivered move asks the customer for the one thing left: his confirmation.
    await _scrollToAndTap(tester, <String>[
      'تأكيد الاستلام',
      'راجع إثبات التسليم',
      'قيّم السواق',
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      for (final Element e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    await shot(tester, '14_delivery_confirmation');
    // Two shots, because the page is longer than a phone now: the details card
    // runs under the sticky bar and the total was never in the picture.
    await _scrollTop(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await shot(tester, '14b_delivery_details');
    await _scrollToAndTap(tester, <String>['بلّغ عن مشكلة']);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The category is required before the button lights up, so the render picks
    // one the way a customer would.
    await tester.tap(find.text('حاجة اتكسرت أو اتخدشت').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'الكنبة وصلت وفيها خدش كبير في القماش من ناحية اليمين');
    await tester.pumpAndSettle();
    await shot(tester, '15_dispute');
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    // A reported problem leaves the move disputed, and a disputed move has
    // nothing left to confirm: the button and its dialog are only there when
    // the delivery is still the customer's to accept.
    // The screen's title is the same words as its button, so the button is
    // found by the control it is, not by its text: `.last` was the AppBar title
    // and the tap went nowhere.
    final Finder confirmButton =
        find.widgetWithText(PrimaryActionButton, 'تأكيد الاستلام');
    if (confirmButton.evaluate().isNotEmpty) {
      await tester.ensureVisible(confirmButton.last);
      await tester.pumpAndSettle();
      await tester.tap(confirmButton.last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, '16_confirm_delivery');
      final Finder dialogConfirm = find.widgetWithText(FilledButton, 'أكّد الاستلام');
      if (dialogConfirm.evaluate().isNotEmpty) {
        await tester.tap(dialogConfirm.last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    // The rating opens empty: no star, no tag, no comment (Hassan, section 9).
    // The first render is that state, because it is the one a customer sees.
    await shot(tester, '17_rating');
    // The rating is reached the way a customer reaches it: a star, then the
    // tags that star earns. Each step is guarded, so a screen that offers no
    // tags (a low star, or a rating already sent) still produces its render
    // instead of failing the whole suite.
    await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
    await tester.pumpAndSettle();
    for (final String tag in <String>['في الميعاد', 'حافظ على البضاعة']) {
      if (find.text(tag).evaluate().isNotEmpty) {
        await tester.tap(find.text(tag).last);
        await tester.pumpAndSettle();
      }
    }
    if (find.byType(TextField).evaluate().isNotEmpty) {
      await tester.enterText(
          find.byType(TextField).last, 'وصل في الميعاد بالظبط والحاجة زي ما هي');
      await tester.pumpAndSettle();
    }
    await shot(tester, '17b_rating_filled');
    for (final Element e in find.byType(Text).evaluate()) {
      final Text t = e.widget as Text;
      if ((t.data ?? '').isNotEmpty) debugPrint('T12: ${t.data}');
    }
  });

  testWidgets('03b shipper home with no active move', (WidgetTester tester) async {
    // The state the coverage report never showed: a customer with nothing running.
    // It is the first screen a new customer sees, and the one that has to sell the
    // booking button.
    await _boot(tester, empty: true);
    await shot(tester, '03b_shipper_home_empty');
  });

  testWidgets('40 moves empty', (WidgetTester tester) async {
    await _boot(tester, empty: true);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '40_moves_empty');
  });

  testWidgets('41 moves no results', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'طنطا');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '41_moves_no_results');
  });

  testWidgets('42 date sheet', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_today_rounded).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '42_date_sheet');
  });

  testWidgets('43 payments empty', (WidgetTester tester) async {
    await _boot(tester, empty: true);
    await tester.tap(find.text('مدفوعاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '43_payments_empty');
  });

  testWidgets('44 language sheet', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('اللغة').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '44_language_sheet');
  });

  testWidgets('45 logout dialog', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الخروج').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '45_logout_dialog');
  });

  testWidgets('46 english moves', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await tester.tap(find.text('My Moves').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '46_moves_en');
  });

  testWidgets('47 english payments', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await tester.tap(find.text('My payments').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '47_payments_en');
  });

  testWidgets('48 english account', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await tester.tap(find.text('My Account').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '48_account_en');
  });

  testWidgets('49 wide moves', (WidgetTester tester) async {
    await _boot(tester, size: const Size(1440, 900));
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '49_moves_wide');
  });

  testWidgets('50 wide account', (WidgetTester tester) async {
    await _boot(tester, size: const Size(1440, 900));
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '50_account_wide');
  });

  testWidgets('51 wide delivery confirmation', (WidgetTester tester) async {
    // Item 20: the same record on a desk-sized window. The content is bounded and
    // centred instead of stretched edge to edge, and the phone layout is untouched
    // (it is shot above at 364 points wide).
    await _boot(tester, size: const Size(1440, 900));
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('الزمالك').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // On a wide window the list is a list-detail: picking a move fills the pane
    // beside it, and the tracking screen is one tap further on.
    await tester.tap(find.text('تابع النقلة').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _scrollToAndTap(tester, <String>[
      'تأكيد الاستلام',
      'راجع إثبات التسليم',
      'قيّم السواق',
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.runAsync(() async {
      for (final Element e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    await shot(tester, '51_delivery_confirmation_wide');
  });

  testWidgets('18 shipper policies', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final List<List<String>> pages = <List<String>>[
      <String>['سياسة الخصوصية', '18_privacy'],
      <String>['سياسة الإلغاء', '19_cancellation'],
      <String>['الشروط والأحكام', '20_terms'],
      <String>['مركز المساعدة', '21_help'],
      <String>['تواصل معانا', '22_contact'],
    ];
    for (final List<String> page in pages) {
      final Finder link = find.text(page[0]).last;
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, page[1]);
      final Finder back = find.byType(BackButton);
      if (back.evaluate().isNotEmpty) {
        await tester.tap(back.first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView).first, const Offset(0, -900));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('18b help search', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final Finder link = find.text('مركز المساعدة').last;
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // An open answer, so the shot shows what the question actually says.
    await tester.tap(find.text('أعمل إيه لو السواق اتأخر؟'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '21b_help_open');
    // Hamza dropped and ة written as ه: the customer's own spelling still finds it.
    await tester.enterText(find.byType(TextField).first, 'الغاء');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '21c_help_search');
    await tester.enterText(find.byType(TextField).first, 'ززززز');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '21d_help_empty');
  });

  testWidgets('19 driver papers', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    for (final Element e in find.byType(Text).evaluate()) {
      final Text t = e.widget as Text;
      if ((t.data ?? '').isNotEmpty) debugPrint('T13: ${t.data}');
    }
    await shot(tester, '19_driver_papers');
    // The papers button sits in the header, above the groups the drag passed.
    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عدّل مستنداتك').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '20_driver_kyc');
    // Tapping a tile asks where the photo comes from, instead of opening the
    // gallery and leaving the camera one screen away with nothing saying so.
    await tester.tap(find.text('وجه بطاقة الرقم القومي').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '20b_driver_kyc_source');
  });

  testWidgets('21 driver pod', (WidgetTester tester) async {
    _podCashRecorded = false;
    await _boot(tester, role: 'driver');
    await tester.tap(find.textContaining('وصلت').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '21_driver_pod');
    for (final Element e in find.byType(Text).evaluate()) {
      final Text t = e.widget as Text;
      if ((t.data ?? '').isNotEmpty) debugPrint('T15: ${t.data}');
    }
  });

  testWidgets('31 driver proof of delivery', (WidgetTester tester) async {
    _atDropoff = false;
    addTearDown(() => _atDropoff = false);
    const MethodChannel picker = MethodChannel('plugins.flutter.io/image_picker');
    int picked = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(picker,
        (MethodCall call) async => 'test/fixtures/proof_${++picked}.png');
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(picker, null));

    // The proof screen loads the job again, and its spinner never settles, so
    // every wait here is bounded pumps rather than pumpAndSettle.
    Future<void> beat() async {
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(tester.takeException(), isNull);
    }

    await _boot(tester, role: 'driver');
    await tester.tap(find.textContaining('وصلت').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('سجّل إثبات التسليم').last);
    await beat();

    // Step 1: the receiver's four-digit code, typed, with the button live.
    await tester.enterText(find.byType(TextField).last, '4182');
    await beat();
    await shot(tester, '31_pod_code');
    await tester.tap(find.text('اتأكد من كود الاستلام').last);
    await beat();

    await tester.runAsync(() async {
      for (final String path in <String>[
        'test/fixtures/proof_1.png',
        'test/fixtures/proof_2.png',
      ]) {
        final ui.Codec codec =
            await ui.instantiateImageCodec(File(path).readAsBytesSync());
        final ui.FrameInfo frame = await codec.getNextFrame();
        final FileImage provider = FileImage(File(path));
        PaintingBinding.instance.imageCache.putIfAbsent(
          provider,
          () => OneFrameImageStreamCompleter(
            Future<ImageInfo>.value(ImageInfo(image: frame.image)),
          ),
        );
      }
    });
    await beat();

    // Step 2: the condition photos. Each capture is looked at before it counts,
    // so the preview is confirmed the way a driver confirms it.
    await tester.tap(find.text('صوّر').last);
    await beat();
    // The look before it counts: full size, zoomable, with the choice to take it
    // again. Shot here, on the first capture, where a driver meets it.
    await shot(tester, '32b_pod_photo_preview');
    await tester.tap(find.text('استخدم الصورة').last);
    await beat();
    await tester.tap(find.text('صوّر').last);
    await beat();
    await tester.tap(find.text('استخدم الصورة').last);
    await beat();
    await shot(tester, '32_pod_photos');

    await _tapNext(tester);
    await beat();

    // Step 3: the signature. There is one pad in this flow now, and it is on the
    // recipient's own screen. The driver's step is the hand-over: the card says
    // what happens and the only thing on it is the button that starts it.
    await tester.ensureVisible(find.text('خلّي المستلم يوقّع').first);
    await beat();
    await shot(tester, '33_pod_hand_over');

    // The phone changes hands: the recipient's own screen, signed by him.
    await beat();
    await tester.tap(find.text('خلّي المستلم يوقّع').first);
    await beat();
    final Finder rpad = find.descendant(
      of: find.byType(RecipientSignScreen),
      matching: find.byType(SignaturePad),
    );
    final Offset rcentre = tester.getCenter(rpad);
    final TestGesture rpen = await tester.startGesture(rcentre + const Offset(-120, 6));
    for (int i = 0; i < 60; i++) {
      final double dy = 14 * math.sin(i * 0.31) + 6 * math.sin(i * 1.19);
      await rpen.moveBy(Offset(3, dy - (i == 0 ? 0 : 14 * math.sin((i - 1) * 0.31) + 6 * math.sin((i - 1) * 1.19))));
      await tester.pump(const Duration(milliseconds: 12));
    }
    await rpen.up();
    await beat();
    await shot(tester, '34_recipient_sign');

    // Confirming renders the signature to a PNG: real async image work, which
    // the fake clock never finishes, so the tap runs where it can.
    await tester.runAsync(() async {
      await tester.tap(find.text('تم الاستلام').last);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await beat();

    // Back on the driver's screen with the signature in hand. This is the state
    // that proves the two pads are one: what he sees here is the image that goes
    // out with the proof, not a second canvas he could sign again.
    await tester.ensureVisible(find.text('تم تسجيل التوقيع').first);
    await beat();
    await shot(tester, '34b_pod_signature_recorded');

    // The receipt, driven from the job the server would have returned.
    //
    // The submit itself does not complete inside the harness: the proof upload
    // reads the photo files and awaits real IO that the fake clock never lets
    // finish, so the screen stays busy and never reaches this state. Rather than
    // fake the whole flow, the screen is pushed with the job the proof endpoint
    // answers with - which is exactly what it renders from, so this shot proves
    // the thing the screen exists to do: show the driver his own figures.
    final Map<String, Object?> delivered = _job(
      id: 'MVZ-2481',
      status: 'delivered',
      pickup: 'المعادي، شارع 9، عمارة 14',
      dropoff: 'مدينة نصر، عباس العقاد، برج النخيل',
      total: 395,
      driver: 'محمود عبد العال',
      driverPhone: '+201001234567',
      receiver: 'سارة منصور',
      receiverPhone: '+201112223334',
      age: const Duration(minutes: 25),
    );
    delivered['cash'] = <String, Object?>{
      'status': 'collected',
      'amount': 395,
      'collectedAmount': 395,
      'confirmedAt': _ago(const Duration(minutes: 1)).toIso8601String(),
      'outstanding': 0,
    };
    // The split comes from the same rule as every other screen: 395 -> 59 and 336.
    // It used to be typed here as 335 and 60, which is fifteen percent rounded the
    // wrong way and one more place the same move disagreed with itself.
    // Pumped on its own, with the app's own theme and localizations, because the
    // submit path cannot complete inside the harness (the proof upload waits on
    // real file IO the fake clock never finishes). The screen renders only from
    // the job it is given, so a real job object is what this proves: the driver's
    // own figures, on the screen he sees after the door closes.
    // The same surface the rest of the set is shot on, so the receipt sits in the
    // PDF beside the screens it follows at the same size.
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(364, 788.5) * 2;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.driver(),
        locale: const Locale('ar'),
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: PodSuccessScreen(
          job: Job.fromJson(delivered),
          onNearby: () {},
          onDetails: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The pump resets the view to the binding's own; the scale goes back on after
    // it, so the receipt is captured at the same 2x as the rest of the set.
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(364, 788.5) * 2;
    await tester.pump();
    await shot(tester, '35_pod_success', of: find.byType(MaterialApp));
    for (final Element e in find.byType(Text).evaluate()) {
      final Text t = e.widget as Text;
      if ((t.data ?? '').isNotEmpty) debugPrint('P3: ${t.data}');
    }
  });

  testWidgets('18 driver active job', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await shot(tester, '18_driver_active');
  });

  testWidgets('19b cancelled move', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Filter to the cancelled ones rather than scrolling a lazy list to the
    // fourth card: the chip is the same list the customer would use.
    await tester.tap(find.text('ملغية').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('#MVZ-2350').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '19b_cancelled_move');
  });

  testWidgets('19 driver offers', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    // ignore: avoid_print
    print('DRIVERTEXTS: ' + tester.widgetList<Text>(find.byType(Text)).map((Text t) => t.data ?? '').take(40).join(' | '));
    await tester.tap(find.text('الطلبات').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '19_driver_offers');
  });

  testWidgets('20 driver wallet', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await tester.tap(find.text('المحفظة').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '20_driver_wallet');
  });

  testWidgets('21 driver account', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '21_driver_account');
  });

  testWidgets('22 ops kyc queue', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await shot(tester, '22_ops_kyc');
  });

  testWidgets('13b report a problem sent', (WidgetTester tester) async {
    // Its own test, because filing the complaint moves the move to 'disputed'
    // server-side: the delivery confirmation screen stops offering the confirm
    // button, so the flow that confirms and rates has to run on an untouched job.
    await _boot(tester);
    await tester.tap(find.text('نقلاتي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.textContaining('الزمالك').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _scrollToAndTap(tester, <String>[
      'تأكيد الاستلام',
      'راجع إثبات التسليم',
      'قيّم السواق',
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _scrollToAndTap(tester, <String>['بلّغ عن مشكلة']);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('حاجة اتكسرت أو اتخدشت').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'الكنبة وصلت وفيها خدش كبير في القماش من ناحية اليمين');
    await tester.pumpAndSettle();
    // Filed for real, so the success state is a shot and not a claim: the
    // reference it tells the customer to quote comes back from the server.
    await tester.tap(find.text('ابعت البلاغ').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '15b_dispute_sent');
  });

  testWidgets('23 ops disputes', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await tester.tap(find.text('الشكاوى').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '23_ops_disputes');
  });

  testWidgets('100 ops appeals', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await tester.tap(find.text('الاعتراضات').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '100_ops_appeals');
  });

  // The sheet as it opens: keeping the decision carries the weight, and the
  // settlement field is not there until a reviewer actually picks a change.
  testWidgets('101 ops appeals decision', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await tester.tap(find.text('الاعتراضات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MVZ-2388').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '101_ops_appeals_decision');
  });

  // The same sheet after a reviewer picks a change: the settlement appears with
  // the consequence spelled out.
  testWidgets('104 ops appeals overturn', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await tester.tap(find.text('الاعتراضات').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('MVZ-2388').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تغيير القرار').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '104_ops_appeals_overturn');
  });

  testWidgets('102 ops appeals wide', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    await tester.tap(find.text('الاعتراضات').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '102_ops_appeals_wide');
  });

  testWidgets('24 ops returns', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await tester.tap(find.text('المرتجعات').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '24_ops_returns');
  });

  testWidgets('06 shipper account', (WidgetTester tester) async {
    await _boot(tester);
    await tester.tap(find.text('حسابي').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '06_shipper_account');
  });

  testWidgets('60 driver home offline', (WidgetTester tester) async {
    _emptyDriver = true;
    _driverOffline = true;
    addTearDown(() => _emptyDriver = false);
    addTearDown(() => _driverOffline = false);
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, '60_driver_home_offline');
  });

  testWidgets('61 driver home available', (WidgetTester tester) async {
    _emptyDriver = true;
    addTearDown(() => _emptyDriver = false);
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, '61_driver_home_available');
  });

  testWidgets('62 driver current move loaded', (WidgetTester tester) async {
    _driverStage = 'loaded';
    addTearDown(() => _driverStage = null);
    await _boot(tester, role: 'driver');
    expect(tester.takeException(), isNull);
    await shot(tester, '62_driver_move_loaded');
  });

  testWidgets('63 driver current move details', (WidgetTester tester) async {
    _driverStage = 'in_transit';
    addTearDown(() => _driverStage = null);
    await _boot(tester, role: 'driver');
    final Finder details = find.text('تفاصيل النقلة');
    for (int i = 0; i < 12 && details.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
      await tester.pumpAndSettle();
    }
    if (details.evaluate().isNotEmpty) {
      // A little further, so the header is clear of the pinned action bar before
      // it is tapped.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(details.first);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await shot(tester, '63_driver_move_details');
  });

  testWidgets('64 driver wallet statement', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await tester.tap(find.text('المحفظة').last);
    await tester.pumpAndSettle();
    // The statement lives under the balance cards, below the fold. Scrolled to
    // it, so the shot shows the statement itself and not the same top of the
    // page as the earnings shot.
    final Finder statementTab = find.text('كشف الحساب');
    if (statementTab.evaluate().isNotEmpty) {
      await tester.ensureVisible(statementTab.first);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await shot(tester, '64_driver_wallet_statement');
    // The second ledger, cash in hand, closes below the fold: a shot of the top
    // of the statement proves nothing about whether that section adds up.
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '64b_driver_wallet_cash');
  });

  testWidgets('65 driver wallet earnings', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await tester.tap(find.text('المحفظة').last);
    await tester.pumpAndSettle();
    // The tab strip sits below the balance cards, so the tab has to be scrolled
    // into view before it can be tapped - a tap on an off-screen widget found
    // the label, did nothing, and produced a second copy of the statement shot.
    final Finder earnings = find.text('أرباح النقلات');
    if (earnings.evaluate().isNotEmpty) {
      await tester.ensureVisible(earnings.last);
      await tester.pumpAndSettle();
      await tester.tap(earnings.last);
      await tester.pumpAndSettle();
      // Stay on the tab strip: scrolled back to the top, the earnings list is
      // below the fold and the shot is the statement again.
      await tester.ensureVisible(find.text('أرباح النقلات').last);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await shot(tester, '65_driver_wallet_earnings');
  });

  testWidgets('66 driver home english', (WidgetTester tester) async {
    _emptyDriver = true;
    addTearDown(() => _emptyDriver = false);
    await _boot(tester, role: 'driver', locale: 'en');
    await _leaveActiveJob(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, '66_driver_home_en');
  });

  testWidgets('67 driver home wide', (WidgetTester tester) async {
    _emptyDriver = true;
    addTearDown(() => _emptyDriver = false);
    await _boot(tester, role: 'driver', size: const Size(1440, 900));
    await _leaveActiveJob(tester);
    expect(tester.takeException(), isNull);
    await shot(tester, '67_driver_home_wide');
  });

  testWidgets('68 ops kyc wide', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    expect(tester.takeException(), isNull);
    await shot(tester, '68_ops_kyc_wide');
  });

  testWidgets('69 ops disputes wide', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    await tester.tap(find.text('الشكاوى').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '69_ops_disputes_wide');
  });

  testWidgets('70 ops returns wide', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    await tester.tap(find.text('المرتجعات').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '70_ops_returns_wide');
  });

  testWidgets('71 ops english', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', locale: 'en');
    expect(tester.takeException(), isNull);
    await shot(tester, '71_ops_kyc_en');
  });

  testWidgets('72 shipper home english', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await shot(tester, '72_shipper_home_en');
  });

  testWidgets('73 request step english', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await _tapAny(tester, <String>['New move']);
    await shot(tester, '73_request_what_en');
  });

  testWidgets('74 tracking english', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    // The button says "Track move". With the old label the tap found nothing and the
    // shot photographed the home screen under the tracking screen's name.
    await _tapAny(tester, <String>['Track move']);
    await shot(tester, '74_tracking_en');
  });

  testWidgets('75 driver move english', (WidgetTester tester) async {
    await _boot(tester, role: 'driver', locale: 'en');
    await shot(tester, '75_driver_move_en');
  });

  testWidgets('76 driver offers english', (WidgetTester tester) async {
    await _boot(tester, role: 'driver', locale: 'en');
    await _leaveActiveJob(tester);
    await tester.tap(find.byIcon(Icons.list_alt_rounded).last);
    await tester.pumpAndSettle();
    expect(find.byType(JobFeedScreen), findsOneWidget);
    expect(find.text('Available requests'), findsWidgets);
    await shot(tester, '76_driver_offers_en');
  });

  testWidgets('77 driver wallet english', (WidgetTester tester) async {
    await _boot(tester, role: 'driver', locale: 'en');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['Wallet']);
    await shot(tester, '77_driver_wallet_en');
  });

  testWidgets('78 driver account english', (WidgetTester tester) async {
    await _boot(tester, role: 'driver', locale: 'en');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['My Account', 'Account']);
    await shot(tester, '78_driver_account_en');
  });

  testWidgets('79 ops disputes english', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', locale: 'en');
    await tester.tap(find.text('Cases').last);
    await tester.pumpAndSettle();
    expect(find.byType(OpsDisputesTab), findsOneWidget);
    final l = AppLocalizations.of(tester.element(find.byType(OpsDisputesTab)));
    expect(find.text(l.opsReviewComplaint), findsWidgets);
    await shot(tester, '79_ops_disputes_en');
  });

  testWidgets('80 ops returns english', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', locale: 'en');
    await _tapAny(tester, <String>['Returns']);
    await shot(tester, '80_ops_returns_en');
  });

  testWidgets('81 ops verification detail', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await _cachePapers(tester);
    await _openReview(tester);
    await tester.pumpAndSettle();
    await shot(tester, '81_ops_review');
  });

  testWidgets('81b ops verification detail wide', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    await _cachePapers(tester);
    await _openReview(tester);
    await tester.pumpAndSettle();
    await shot(tester, '81b_ops_review_wide');
  });

  testWidgets('82 ops verification detail english', (WidgetTester tester) async {
    await _boot(tester, role: 'ops', locale: 'en');
    await _cachePapers(tester);
    await _openReview(tester);
    await tester.pumpAndSettle();
    await shot(tester, '82_ops_review_en');
  });

  testWidgets('82b missing papers stay visible', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await _openReview(tester, complete: false);
    await shot(tester, '82b_ops_missing_papers');
  });

  testWidgets('83 ops complaint case', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    // The complaint's own photo is on this screen; without its bytes the shot shows
    // a broken image, which reads as a product bug rather than a fixture gap.
    await _cachePapers(tester);
    await _tapAny(tester, <String>['الشكاوى']);
    await _tapAny(tester, <String>['مراجعة الشكوى']);
    await shot(tester, '83_ops_complaint_case');
  });

  testWidgets('83b ops complaint evidence', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await _cachePapers(tester);
    await _tapAny(tester, <String>['الشكاوى']);
    await tester.pumpAndSettle();
    // Open the case itself, then scroll to the evidence it is built on.
    await _tapAny(tester, <String>['مراجعة الشكوى']);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -640));
    await tester.pumpAndSettle();
    await shot(tester, '83b_ops_complaint_evidence');
  });

  testWidgets('83c ops complaint case wide', (WidgetTester tester) async {
    // Item 20: the case as a comparison. Driver's photographs and the customer's
    // side by side at the same size, which is the layout the phone cannot have.
    await _boot(tester, role: 'ops', size: const Size(1440, 900));
    await _cachePapers(tester);
    await _tapAny(tester, <String>['الشكاوى']);
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['مراجعة الشكوى']);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (final Element e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
    await _scrollToAndTap(tester, <String>['الأدلة']);
    await tester.pumpAndSettle();
    await shot(tester, '83c_ops_complaint_case_wide');
  });

  testWidgets('84 ops complaint decision', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await _cachePapers(tester);
    await _tapAny(tester, <String>['الشكاوى']);
    await _tapAny(tester, <String>['مراجعة الشكوى']);
    // The decision sits at the foot of the case, under the evidence: a reviewer
    // reads before deciding, so the shot has to scroll to it like a person would.
    expect(await _scrollToAndTap(tester, <String>['حل الشكوى']), isTrue);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.pumpAndSettle();
    await shot(tester, '84_ops_complaint_decision');
  });

  testWidgets('85 ops return case', (WidgetTester tester) async {
    await _boot(tester, role: 'ops');
    await _tapAny(tester, <String>['المرتجعات']);
    await _tapAny(tester, <String>['عرض التفاصيل']);
    await shot(tester, '85_ops_return_case');
  });

  testWidgets('86 driver payout sheet', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['المحفظة']);
    await _tapAny(tester, <String>['اطلب سحب']);
    await shot(tester, '86_driver_payout_sheet');
  });

  testWidgets('87 commission settlement', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['المحفظة']);
    await _tapAny(tester, <String>['تسوية العمولة']);
    await shot(tester, '87_commission_settle');
  });

  testWidgets('88 profile edit', (WidgetTester tester) async {
    await _boot(tester);
    await _tapAny(tester, <String>['حسابي']);
    await _tapAny(tester, <String>['تعديل البيانات']);
    await shot(tester, '88_profile_edit');
  });

  testWidgets('89 change phone', (WidgetTester tester) async {
    await _boot(tester);
    await _tapAny(tester, <String>['حسابي']);
    await _tapAny(tester, <String>['تغيير رقم الموبايل']);
    await shot(tester, '89_change_phone');
  });

  testWidgets('89b change phone code', (WidgetTester tester) async {
    await _boot(tester);
    await _tapAny(tester, <String>['حسابي']);
    await _tapAny(tester, <String>['تغيير رقم الموبايل']);
    // A different number from the one on the account: the screen refuses the
    // current one, which is its own test above.
    await tester.enterText(find.byType(TextField).last, '01098765432');
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['ابعت كود التحقق']);
    await shot(tester, '89b_change_phone_code');
  });

  testWidgets('90 delete account', (WidgetTester tester) async {
    await _boot(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['حذف الحساب']);
    await shot(tester, '90_delete_account');
  });

  testWidgets('91 address book', (WidgetTester tester) async {
    _seededAddresses = true;
    addTearDown(() => _seededAddresses = false);
    await _boot(tester);
    await _tapAny(tester, <String>['حجز نقلة']);
    await _tapAny(tester, <String>['أثاث']);
    await _tapAny(tester, <String>['كنبة']);
    await _tapAny(tester, <String>['إضافة للحمولة']);
    await _tapNext(tester);
    await shot(tester, '91_address_book');
  });

  testWidgets('99 appeal a decided complaint', (WidgetTester tester) async {
    await _boot(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['الشكاوي', 'شكاويّ']);
    await tester.pumpAndSettle();
    // The decided case, opened from the customer's own list, then the appeal
    // button the tracking screen offers while the backend says it is eligible.
    await tester.tap(find.textContaining('2388').first);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['اعترض على القرار']);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, '99_appeal');
  });

  testWidgets('92 complaints screen', (WidgetTester tester) async {
    await _boot(tester);
    // The customer's own photo on the case needs its bytes in the cache, or the
    // shot shows a broken image and the review cannot tell a fixture gap from a
    // rendering bug.
    await _cachePapers(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['الشكاوي', 'شكاويّ']);
    await tester.pumpAndSettle();
    await shot(tester, '92_complaints');

    // The tracking screen for one case: the timeline, the decision and the
    // appeal the customer can still raise.
    // The card label carries bidi isolates, so it is matched by its digits.
    await tester.tap(find.textContaining('2388').first);
    await tester.pumpAndSettle();
    await shot(tester, '92b_complaint_detail');

    // The decision and the appeal sit under the fold; a reviewer has to see them.
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await shot(tester, '92c_complaint_decision');
  });

  testWidgets('92d complaint waiting on the customer', (WidgetTester tester) async {
    // Decision 9 from the customer's side: ops asked a question, the case is with
    // him, and the screen says so with one action.
    await _boot(tester);
    await _cachePapers(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['الشكاوي', 'شكاويّ']);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('2377').first);
    await tester.pumpAndSettle();
    await shot(tester, '92d_complaint_awaiting_info');

    // The answer, in the sheet the action opens.
    await _scrollToAndTap(tester, <String>['ابعت المعلومات المطلوبة']);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'دي صورة الكسر من قريب، والكرتونة كانت مفتوحة من الجنب.');
    await tester.pumpAndSettle();
    await shot(tester, '92e_complaint_answer');
  });

  testWidgets('96 driver cash at the door', (WidgetTester tester) async {
    _driverStage = 'at_dropoff';
    addTearDown(() => _driverStage = null);
    await _boot(tester, role: 'driver');
    final Finder collect = find.text('حصّلت المبلغ');
    // The card sits under the destination and the receiver; the list builds it
    // whether or not it is on screen, so the drags are unconditional.
    for (int i = 0; i < 5; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -260));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    await shot(tester, '96_driver_cash_collect');
    if (collect.evaluate().isNotEmpty) {
      await tester.tap(collect.first);
      await tester.pumpAndSettle();
      await shot(tester, '97_driver_cash_confirm');
      await tester.tap(find.text('إلغاء').last);
      await tester.pumpAndSettle();
    }
    final Finder problem = find.text('مشكلة في التحصيل');
    if (problem.evaluate().isNotEmpty) {
      await tester.tap(problem.first);
      await tester.pumpAndSettle();
      await shot(tester, '98_driver_cash_problem');
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('94 driver areas', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.pumpAndSettle();
    // The work preferences sit below the header and the data group.
    for (int i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
    }
    await _tapAny(tester, <String>['مناطق العمل']);
    await tester.pumpAndSettle();
    await shot(tester, '94_driver_areas');
  });

  testWidgets('103 driver preferences', (WidgetTester tester) async {
    await _boot(tester, role: 'driver');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['حسابي']);
    await tester.pumpAndSettle();
    for (int i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
    }
    await _tapAny(tester, <String>['الملاحة وصوت التنبيه']);
    await tester.pumpAndSettle();
    await shot(tester, '103_driver_preferences');
  });

  testWidgets('95 driver areas english', (WidgetTester tester) async {
    await _boot(tester, role: 'driver', locale: 'en');
    await _leaveActiveJob(tester);
    await _tapAny(tester, <String>['My Account']);
    await tester.pumpAndSettle();
    for (int i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
    }
    await _tapAny(tester, <String>['Working areas']);
    await tester.pumpAndSettle();
    await shot(tester, '95_driver_areas_en');
  });

  testWidgets('93 policy english', (WidgetTester tester) async {
    await _boot(tester, locale: 'en');
    await _tapAny(tester, <String>['My Account', 'Account']);
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _tapAny(tester, <String>['Privacy policy', 'Privacy']);
    await shot(tester, '93_policy_en');
  });

}
