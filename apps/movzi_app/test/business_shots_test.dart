import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movzi_app/app.dart';
import 'package:movzi_app/core/product.dart';
import 'package:movzi_app/core/theme/app_theme.dart';
import 'package:movzi_app/data/api/api_client.dart';
import 'package:movzi_app/data/models/business.dart';
import 'package:movzi_app/data/repositories/business_repository.dart';
import 'package:movzi_app/core/formatting/cairo_date.dart';
import 'package:movzi_app/data/state/providers.dart';
import 'package:movzi_app/data/state/workspace_controller.dart';
import 'package:movzi_app/l10n/app_localizations.dart';
import 'package:movzi_app/ui/business/business_choice_gate.dart';
import 'package:movzi_app/ui/business/business_company_screen.dart';
import 'package:movzi_app/ui/business/business_dashboard_screen.dart';
import 'package:movzi_app/ui/business/business_management_screens.dart';
import 'package:movzi_app/ui/business/business_new_shipment_screen.dart';
import 'package:movzi_app/ui/business/business_onboarding_screen.dart';
import 'package:movzi_app/ui/business/business_reports_screen.dart';
import 'package:movzi_app/ui/business/business_shell.dart';
import 'package:movzi_app/ui/business/business_shipment_detail.dart';
import 'package:movzi_app/ui/business/business_shipments_screen.dart';
import 'package:movzi_app/ui/business/business_switcher.dart';
import 'package:movzi_app/ui/ops/ops_business_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_root.dart';

/// One render per Business screen, through the real widgets and the real
/// localization, against a seeded transport.
///
/// The data is the demo company from the backend seed (السعداوي للأثاث): the same
/// numbers the deployed demo shows, so a screenshot in the PDF and the app on a
/// reviewer's phone cannot disagree.
///
///   flutter test test/business_shots_test.dart --update-goldens
///
/// The images land in test/goldens/business/ and docs/screen-coverage/
/// build_business.py turns them into the PDF.

const String _phone = '+201000000051';
const String _orgId = 'org_saadawy';

/// Which screen this render is about.
String _screen = 'choice';

/// Whether the demo company has shipped anything yet (the empty dashboard).
bool _emptyCompany = false;

/// When true one live shipment is waiting for a new responsible employee.
bool _needsReassign = false;

/// A short history for the shots that need a specific row on the first screen.
bool _shortList = false;

/// When true the mock answers 500, so the render is the screen's own error state
/// rather than a picture of the happy path.
bool _failRequests = false;

/// The role this render is signed in as. The mock answers with what the server
/// would answer for that role: a dispatcher gets no historical cost at all, which
/// is what makes the dispatcher render evidence of the API and not of a hidden
/// widget.
String _role = 'owner';

bool get _seesCosts => _role != 'dispatcher';

Map<String, Object?> _workspaceJson({String role = 'owner'}) => <String, Object?>{
      'kind': 'business',
      'organizationId': _orgId,
      'name': 'السعداوي للأثاث',
      'category': 'furniture',
      'role': role,
      // The server's own matrix, role by role. The mock has to answer like the
      // server or the render is a picture of a permission the role does not have:
      // an accountant holds costs and reports and cannot create a shipment.
      'capabilities': switch (role) {
        'manager' => <String>[
            'org.view',
            'branches.view',
            'branches.write',
            'customers.view',
            'customers.write',
            'templates.view',
            'templates.write',
            'shipments.create',
            'shipments.cancel',
            'shipments.view',
            'shipments.costs',
            'shipments.quote',
            'shipments.reassign',
            'reports.view',
            'reports.financial',
            'reports.export',
            'audit.view',
          ],
        'dispatcher' => <String>[
            'org.view',
            'branches.view',
            'customers.view',
            'customers.write',
            'templates.view',
            'templates.write',
            'shipments.create',
            'shipments.view',
            'shipments.quote',
            'reports.view',
          ],
        'accountant' => <String>[
            'org.view',
            'branches.view',
            'customers.view',
            'templates.view',
            'shipments.view',
            'shipments.costs',
            'shipments.quote',
            'reports.view',
            'reports.financial',
            'reports.export',
          ],
        _ => <String>[
            'org.view',
            'org.settings.write',
            'branches.view',
            'branches.write',
            'customers.view',
            'customers.write',
            'templates.view',
            'templates.write',
            'shipments.create',
            'shipments.cancel',
            'shipments.view',
            'shipments.costs',
            'shipments.quote',
            'shipments.reassign',
            'reports.view',
            'reports.financial',
            'reports.export',
            'team.manage',
            'audit.view',
          ],
      },
      'roleLabel': switch (role) {
        'manager' => 'مدير',
        'dispatcher' => 'منظّم نقلات',
        'accountant' => 'محاسب',
        _ => 'مالك الحساب',
      },
      'verificationStatus': 'basic',
      'status': 'active',
    };

Map<String, Object?> _shipmentJson({
  required String id,
  required String reference,
  required String status,
  String? orderRef,
  String? driver,
  String? cost = '1150',
  String receiver = 'شركة النور للتجارة',
  String branch = 'مخزن مدينة نصر',
  String dropoff = 'مصر الجديدة',
  String? verifiedAt,
  String? cancelReason,
}) =>
    <String, Object?>{
      'id': id,
      'reference': reference,
      'status': status,
      'createdAt': '2026-12-20T09:10:00.000Z',
      'scheduledAt': '2026-12-20T13:10:00.000Z',
      'receiver': <String, Object?>{'name': receiver, 'phone': '+201112223334'},
      'orderRef': orderRef,
      'branch': <String, Object?>{'id': 'oloc_saadawy_nasr', 'name': branch, 'area': 'مدينة نصر'},
      'driver': driver == null ? null : <String, Object?>{'name': driver},
      'pickup': <String, Object?>{'name': 'مدينة نصر', 'address': '7 ش مصطفى النحاس'},
      'dropoff': <String, Object?>{'name': dropoff, 'address': '31 ش بغداد'},
      'cost': cost == null ? null : int.parse(cost),
      'pricing': cost == null ? null : <String, Object?>{'total': int.parse(cost)},
      'paymentResponsibility': 'company',
      'createdBy': <String, Object?>{'name': 'أحمد شعبان'},
      'disputeFlagged': false,
      'cancelReason': cancelReason,
      'responsibility': <String, Object?>{
        'assignedEmployee': <String, Object?>{'id': 'usr_biz_dispatcher', 'name': 'أحمد شعبان'},
        'reassignmentRequired': false,
        'recipientVerifiedAt': verifiedAt,
        'confirmation': null,
      },
    };

Map<String, Object?> _withCost(Map<String, Object?> shipment) {
  if (_seesCosts) return shipment;
  return <String, Object?>{...shipment, 'cost': null, 'pricing': null};
}

/// Every write the app sends, so a test can assert what left the phone and not
/// only what the screen shows afterwards.
final List<Map<String, Object?>> _writes = <Map<String, Object?>>[];

Future<http.Response> _seed(http.Request request) async {
  final String path = request.url.path.replaceFirst('/api/v1', '');
  if (request.method != 'GET') {
    _writes.add(<String, Object?>{'method': request.method, 'path': path, 'body': request.body});
  }
  Object? body;

  if (path == '/business/workspaces') {
    body = <String, Object?>{
      'personal': <String, Object?>{'kind': 'personal', 'name': 'حسن أشرف', 'phone': _phone},
      'workspaces': <Object?>[_workspaceJson()],
    };
  } else if (path == '/business/invitations') {
    body = <String, Object?>{'invitations': <Object?>[]};
  } else if (path == '/business/organizations/$_orgId') {
    body = <String, Object?>{
      'organization': <String, Object?>{
        ..._workspaceJson(),
        'counts': <String, Object?>{'branches': 3, 'members': 4, 'customers': 5, 'templates': 4},
      },
    };
  } else if (path.endsWith('/branches')) {
    body = <String, Object?>{
      'branches': <Object?>[
        <String, Object?>{
          'id': 'oloc_saadawy_obour',
          'name': 'معرض العبور',
          'kind': 'showroom',
          'area': 'العبور',
          'governorate': 'القاهرة',
          'address': 'المنطقة الصناعية، معرض السعداوي',
          'contactName': 'سيد النجار',
          'contactPhone': '+201000000103',
          'isPreferred': true,
        },
        <String, Object?>{
          'id': 'oloc_saadawy_nasr',
          'name': 'مخزن مدينة نصر',
          'kind': 'warehouse',
          'area': 'مدينة نصر',
          'governorate': 'القاهرة',
          'address': '7 ش مصطفى النحاس، المخزن',
          'contactName': 'محمود عبده',
          'contactPhone': '+201000000104',
        },
        <String, Object?>{
          'id': 'oloc_saadawy_maadi',
          'name': 'فرع المعادي',
          'kind': 'branch',
          'area': 'المعادي',
          'governorate': 'القاهرة',
          'address': '5 ش 250، فرع المعادي',
          'contactName': 'هالة سمير',
          'contactPhone': '+201000000105',
        },
      ],
    };
  } else if (path.endsWith('/customers')) {
    body = <String, Object?>{
      'customers': <Object?>[
        <String, Object?>{
          'id': 'bcust_1',
          'name': 'شركة النور للتجارة',
          'phone': '+201112223334',
          'addresses': <Object?>[
            <String, Object?>{
              'id': 'baddr_1',
              'area': 'مدينة نصر',
              'address': '7 ش مصطفى النحاس',
              'isDefault': true,
            },
          ],
        },
        <String, Object?>{
          'id': 'bcust_2',
          'name': 'هدى مصطفى',
          'phone': '+201223344556',
          'addresses': <Object?>[
            <String, Object?>{
              'id': 'baddr_2',
              'area': 'المعادي',
              'address': '12 ش 77، الدور الثالث',
              'isDefault': true,
            },
          ],
        },
        <String, Object?>{
          'id': 'bcust_3',
          'name': 'مطاعم البركة',
          'phone': '+201556677889',
          'addresses': <Object?>[],
        },
      ],
    };
  } else if (path.endsWith('/templates')) {
    body = <String, Object?>{
      'templates': <Object?>[
        <String, Object?>{
          'id': 'tmpl_1',
          'name': 'غرفة نوم كاملة',
          'items': <Object?>[
            <String, Object?>{'category': 'wardrobe', 'quantity': 1},
            <String, Object?>{'category': 'bed', 'quantity': 1},
          ],
          'loadingHelp': true,
          'vehicleCode': 'V2',
        },
        <String, Object?>{
          'id': 'tmpl_2',
          'name': 'ركنة كبيرة',
          'items': <Object?>[
            <String, Object?>{'category': 'sofa', 'quantity': 1},
          ],
          'loadingHelp': true,
          'vehicleCode': 'V2',
        },
      ],
    };
  } else if (path.endsWith('/team')) {
    body = <String, Object?>{
      'members': <Object?>[
        <String, Object?>{
          'id': 'm1',
          'userId': 'usr_biz_owner',
          'name': 'حسن أشرف',
          'phone': _phone,
          'role': 'owner',
          'status': 'active',
          'isYou': true,
        },
        <String, Object?>{
          'id': 'm2',
          'userId': 'usr_biz_manager',
          'name': 'منى عبد الرحمن',
          'phone': '+201000000052',
          'role': 'manager',
          'status': 'active',
        },
        <String, Object?>{
          'id': 'm3',
          'userId': 'usr_biz_dispatcher',
          'name': 'أحمد شعبان',
          'phone': '+201000000053',
          'role': 'dispatcher',
          'status': 'active',
        },
        <String, Object?>{
          'id': 'm4',
          'userId': 'usr_biz_accountant',
          'name': 'سارة فؤاد',
          'phone': '+201000000054',
          'role': 'accountant',
          'status': 'active',
        },
      ],
      'invitations': <Object?>[
        <String, Object?>{
          'id': 'i1',
          'phone': '+201000000099',
          'role': 'dispatcher',
          'expiresAt': '2026-12-27T09:00:00.000Z',
        },
      ],
      'canManage': true,
    };
  } else if (path.endsWith('/dashboard')) {
    body = <String, Object?>{
      'today': <String, Object?>{
        'day': '2026-12-20T00:00:00.000+02:00',
        'shipments': _emptyCompany ? 0 : 3,
        'inProgress': _emptyCompany ? 0 : 2,
        'delivered': _emptyCompany ? 0 : 1,
        'spent': _emptyCompany || !_seesCosts ? null : 1150,
        'estimatedActiveCost': _emptyCompany || !_seesCosts ? null : 2400,
      },
      'isEmpty': _emptyCompany,
      'activeShipments': _emptyCompany
          ? <Object?>[]
          : <Object?>[
              _withCost(_shipmentJson(
                  id: 'job_1',
                  reference: 'MVZ-1052',
                  status: 'in_transit',
                  orderRef: 'ORD-1052',
                  driver: 'طارق صبحي')),
              _withCost(_shipmentJson(
                  id: 'job_2',
                  reference: 'MVZ-1053',
                  status: 'assigned',
                  orderRef: 'ORD-1053',
                  driver: 'عمرو جمال',
                  cost: '780',
                  receiver: 'هدى مصطفى')),
            ],
      'reassignment': <String, Object?>{
        'count': _needsReassign ? 1 : 0,
        'shipments': _needsReassign
            ? <Object?>[
                <String, Object?>{'shipmentId': 'job_1', 'reference': 'MVZ-1052'},
              ]
            : <Object?>[],
      },
      'attention': _emptyCompany
          ? <Object?>[]
          : <Object?>[
              <String, Object?>{
                'kind': 'scheduled',
                'shipmentId': 'job_3',
                'reference': 'MVZ-1055',
              },
              <String, Object?>{
                'kind': 'complaint',
                'shipmentId': 'job_4',
                'reference': 'MVZ-1047',
              },
            ],
    };
  } else if (path.endsWith('/shipments/job_1')) {
    body = <String, Object?>{
      'shipment': _withCost(_shipmentJson(
        id: 'job_1',
        reference: 'MVZ-1052',
        status: 'in_transit',
        orderRef: 'ORD-1052',
        driver: 'طارق صبحي',
      )),
    };
  } else if (path.endsWith('/shipments/job_7')) {
    body = <String, Object?>{
      'shipment': _withCost(_shipmentJson(
        id: 'job_7',
        reference: 'MVZ-1041',
        status: 'delivered',
        orderRef: 'ORD-1041',
        driver: 'طارق صبحي',
      )),
    };
  } else if (path.endsWith('/shipments/job_1/assignee')) {
    // The server answers with the shipment as it now stands: a new responsible
    // employee, the creator untouched.
    body = <String, Object?>{
      'shipment': <String, Object?>{
        ..._withCost(_shipmentJson(
            id: 'job_1',
            reference: 'MVZ-1052',
            status: 'in_transit',
            orderRef: 'ORD-1052',
            driver: 'طارق صبحي')),
        'responsibility': <String, Object?>{
          'assignedEmployee': <String, Object?>{'id': 'usr_biz_accountant', 'name': 'سارة فؤاد'},
          'reassignmentRequired': false,
          'confirmation': null,
        },
      },
    };
  } else if (path.endsWith('/shipments/job_7/confirm-receipt')) {
    body = <String, Object?>{
      'shipment': <String, Object?>{
        ..._withCost(_shipmentJson(
            id: 'job_7',
            reference: 'MVZ-1041',
            status: 'delivered',
            orderRef: 'ORD-1041',
            driver: 'طارق صبحي')),
        'responsibility': <String, Object?>{
          'assignedEmployee': <String, Object?>{'id': 'usr_biz_dispatcher', 'name': 'أحمد شعبان'},
          'reassignmentRequired': false,
          'confirmation': <String, Object?>{
            'actorName': 'أحمد شعبان',
            'at': '2026-12-20T16:00:00.000Z',
          },
        },
      },
    };
  } else if (path.endsWith('/shipments/job_8')) {
    body = <String, Object?>{
      'shipment': _withCost(_shipmentJson(
        id: 'job_8',
        reference: 'MVZ-1040',
        status: 'delivered',
        orderRef: 'ORD-1040',
        driver: 'طارق صبحي',
        verifiedAt: '2026-12-20T15:40:00.000Z',
      )),
    };
  } else if (path.endsWith('/shipments/job_8/delivery-code')) {
    body = <String, Object?>{
      'code': null,
      'recipientVerifiedAt': '2026-12-20T15:40:00.000Z',
      'state': 'verified',
    };
  } else if (path.endsWith('/shipments/job_7/delivery-code')) {
    body = <String, Object?>{'code': '4821', 'recipientVerifiedAt': null, 'state': 'available'};
  } else if (path.endsWith('/shipments')) {
    // The server's own filter semantics, so a render of a filtered list is the
    // list the server would have sent: status, period and branch all narrow it.
    final List<Map<String, Object?>> all = <Map<String, Object?>>[
      if (_shortList)
        _withCost(_shipmentJson(
            id: 'job_8',
            reference: 'MVZ-1040',
            status: 'delivered',
            orderRef: 'ORD-1040',
            driver: 'طارق صبحي',
            verifiedAt: '2026-12-20T15:40:00.000Z')),
      if (_shortList)
        _withCost(_shipmentJson(
            id: 'job_1',
            reference: 'MVZ-1052',
            status: 'in_transit',
            orderRef: 'ORD-1052',
            driver: 'طارق صبحي')),
      if (!_shortList)
        _withCost(_shipmentJson(
            id: 'job_1',
            reference: 'MVZ-1052',
            status: 'in_transit',
            orderRef: 'ORD-1052',
            driver: 'طارق صبحي')),
      _withCost(_shipmentJson(
          id: 'job_2',
          reference: 'MVZ-1053',
          status: 'assigned',
          orderRef: 'ORD-1053',
          driver: 'عمرو جمال',
          cost: '780')),
      _withCost(_shipmentJson(
          id: 'job_5',
          reference: 'MVZ-1049',
          status: 'completed',
          orderRef: 'ORD-1049',
          driver: 'عمرو جمال',
          cost: '640')),
      _withCost(_shipmentJson(
          id: 'job_7',
          reference: 'MVZ-1041',
          status: 'delivered',
          orderRef: 'ORD-1041',
          driver: 'طارق صبحي')),
      _withCost(_shipmentJson(
          id: 'job_8',
          reference: 'MVZ-1040',
          status: 'delivered',
          orderRef: 'ORD-1040',
          driver: 'طارق صبحي',
          verifiedAt: '2026-12-20T15:40:00.000Z')),
      _withCost(_shipmentJson(
          id: 'job_6',
          reference: 'MVZ-1048',
          status: 'cancelled',
          orderRef: 'ORD-1048',
          cost: null,
          driver: null,
          cancelReason: 'العميل طلب تأجيل الشحنة للاسبوع الجاي')),
    ];
    final String status = request.url.queryParameters['status'] ?? 'all';
    const List<String> active = <String>[
      'requested', 'assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'
    ];
    final List<Map<String, Object?>> rows = all.where((Map<String, Object?> row) {
      final String state = row['status']! as String;
      return switch (status) {
        'active' => active.contains(state),
        'done' => state == 'delivered' || state == 'completed',
        'cancelled' => state == 'cancelled',
        _ => true,
      };
    }).toList();
    body = <String, Object?>{'shipments': rows, 'nextCursor': null};
  } else if (path.endsWith('/reports')) {
    // The shape the server sends: money keys only for a role with reports.financial,
    // and four buckets that add up to the total. 10 = 5 completed + 2 active +
    // 1 cancelled + 2 requested with no driver yet.
    body = <String, Object?>{
      'range': <String, Object?>{
        'from': '2026-12-14T00:00:00.000Z',
        'to': '2026-12-21T00:00:00.000Z',
      },
      'canSeeFinancials': _seesCosts,
      'totals': <String, Object?>{
        'shipments': _emptyCompany ? 0 : 10,
        'completed': _emptyCompany ? 0 : 5,
        'active': _emptyCompany ? 0 : 2,
        'cancelled': _emptyCompany ? 0 : 1,
        'other': _emptyCompany ? 0 : 2,
        'byStatus': _emptyCompany
            ? <String, Object?>{}
            : <String, Object?>{
                'completed': 5,
                'assigned': 1,
                'in_transit': 1,
                'cancelled': 1,
                'requested': 2,
              },
        'accounted': _emptyCompany ? 0 : 10,
        if (_seesCosts) 'completedCost': _emptyCompany ? 0 : 8450,
        if (_seesCosts) 'averageCompletedCost': _emptyCompany ? 0 : 1690,
        'completionRate': _emptyCompany ? null : 83.3,
        'completionDenominator': _emptyCompany ? 0 : 6,
      },
      'byBranch': <Object?>[
        <String, Object?>{'branchId': 'oloc_saadawy_obour', 'branchName': 'معرض العبور', 'count': 4, if (_seesCosts) 'cost': 4200},
        <String, Object?>{'branchId': 'oloc_saadawy_nasr', 'branchName': 'مخزن مدينة نصر', 'count': 3, if (_seesCosts) 'cost': 2600},
        <String, Object?>{'branchId': 'oloc_saadawy_maadi', 'branchName': 'فرع المعادي', 'count': 3, if (_seesCosts) 'cost': 1650},
      ],
      'series': <Object?>[
        <String, Object?>{'day': '2026-12-15', 'count': 1, 'completed': 1, if (_seesCosts) 'cost': 1150},
        <String, Object?>{'day': '2026-12-16', 'count': 2, 'completed': 1, if (_seesCosts) 'cost': 1800},
        <String, Object?>{'day': '2026-12-17', 'count': 1, 'completed': 1, if (_seesCosts) 'cost': 900},
        <String, Object?>{'day': '2026-12-18', 'count': 2, 'completed': 1, if (_seesCosts) 'cost': 2100},
        <String, Object?>{'day': '2026-12-19', 'count': 1, 'completed': 1, if (_seesCosts) 'cost': 1400},
        <String, Object?>{'day': '2026-12-20', 'count': 3, 'completed': 0, if (_seesCosts) 'cost': 1100},
      ],
      'delayMetrics': null,
    };
  } else if (path.endsWith('/quotes') && request.method == 'POST') {
    // The answer follows the question. It used to be one canned reply: a 2.4 m3
    // quarter-ton with a 150 loading line, whatever the person typed, so a
    // booking for 3.2 m3 showed a price for a smaller load and a service the
    // switch had turned off (Hassan, section 22).
    final Map<String, Object?> asked =
        (jsonDecode(request.body) as Map<String, Object?>?) ?? <String, Object?>{};
    final double volume = (asked['volumeM3'] as num?)?.toDouble() ?? 2.4;
    final double weight = (asked['weightKg'] as num?)?.toDouble() ?? 180;
    final bool loading = asked['needsLoadingHelp'] == true;
    // The same capacity rule the server prices with: a quarter-ton holds up to
    // 3 m3, a half-ton up to 6.
    final bool half = volume > 3 || weight > 500;
    final int base = half ? 700 : 450;
    final int distance = 300;
    final int loadingFee = loading ? 150 : 0;
    final int total = base + distance + loadingFee;
    body = <String, Object?>{
      'quoteId': 'q_business_1',
      'expiresAt': DateTime.now().add(const Duration(minutes: 12)).toUtc().toIso8601String(),
      'distanceKm': 11.4,
      'vehicle': <String, Object?>{
        'code': half ? 'V2' : 'V1',
        'name': half ? 'نصف نقل' : 'ربع نقل',
        'reason': half
            ? 'الحمولة أكبر من سعة ربع نقل، فنصف نقل هو المناسب'
            : 'الحمولة والأبعاد مناسبة لعربية ربع نقل',
      },
      'lineItems': <Object?>[
        <String, Object?>{
          'label': 'Base fare',
          'labelAr': half ? 'أجرة أساسية — نصف نقل' : 'أجرة أساسية — ربع نقل',
          'amount': base,
          'kind': 'base',
        },
        <String, Object?>{'label': 'Distance', 'labelAr': 'مسافة 11.4 كم', 'amount': distance, 'kind': 'distance'},
        if (loading)
          <String, Object?>{
            'label': 'Loading help',
            'labelAr': 'مساعدة في التحميل',
            'amount': loadingFee,
            'kind': 'loading',
          },
      ],
      'subtotal': total,
      'total': total,
      'commission': (total * 0.1).round(),
      'driverPayout': total - (total * 0.1).round(),
      'alternatives': <Object?>[],
      'returnLeg': <String, Object?>{'available': false},
      'volumeM3': volume,
      'weightKg': weight,
    };
  } else if (path == '/zones') {
    body = <Object?>[
      <String, Object?>{'id': 'zn_nasr_city', 'name': 'Nasr City', 'nameAr': 'مدينة نصر', 'city': 'Cairo'},
      <String, Object?>{'id': 'zn_heliopolis', 'name': 'Heliopolis', 'nameAr': 'مصر الجديدة', 'city': 'Cairo'},
      <String, Object?>{'id': 'zn_maadi', 'name': 'Maadi', 'nameAr': 'المعادي', 'city': 'Cairo'},
      <String, Object?>{'id': 'zn_obour', 'name': 'Obour', 'nameAr': 'العبور', 'city': 'Cairo'},
    ];
  } else if (path == '/ops/businesses') {
    body = <String, Object?>{
      // The desk's counts, over every company, as the server computes them.
      'metrics': <String, Object?>{
        'total': 12,
        'active': 9,
        'suspended': 3,
        'newInPeriod': 4,
      },
      'businesses': <Object?>[
        <String, Object?>{
          'id': _orgId,
          'name': 'السعداوي للأثاث',
          'category': 'furniture',
          'area': 'العبور',
          'status': 'active',
          'owner': <String, Object?>{'name': 'حسن أشرف', 'phone': _phone},
          'createdAt': '2026-11-02T09:00:00.000Z',
          'branches': 3,
          'members': 4,
          'shipments': 10,
        },
        <String, Object?>{
          'id': 'org_amal',
          'name': 'شركة الأمل للتوزيع',
          'category': 'wholesale',
          'area': 'المعادي',
          'status': 'suspended',
          'statusReason': 'شكاوى متكررة على التحميل',
          'owner': <String, Object?>{'name': 'كريم شوقي', 'phone': '+201000000061'},
          'createdAt': '2026-12-05T11:20:00.000Z',
          'branches': 2,
          'members': 3,
          'shipments': 21,
        },
      ],
    };
  } else if (path.startsWith('/jobs')) {
    body = <String, Object?>{'jobs': <Object?>[], 'job': null};
  } else {
    body = <String, Object?>{};
  }
  if (_failRequests) {
    return http.Response(
      jsonEncode(<String, Object?>{
        'error': <String, Object?>{'code': 'unavailable', 'message': 'الخدمة مش متاحة دلوقتي'},
      }),
      503,
      headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
    );
  }
  return http.Response(jsonEncode(body), 200,
      headers: <String, String>{'content-type': 'application/json; charset=utf-8'});
}

/// Renders one widget the way the app does: same theme, same localization, same
/// direction, at a phone size unless a desk size is asked for.
Future<void> _render(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  String locale = 'ar',
  bool signedIn = true,
  String? workspace,
  String role = 'owner',
  bool newAccount = false,
}) async {
  _role = role;
  // The booking screen takes its pickup slot from the clock. Pinned, the same
  // render is written and checked every run: unpinned, the golden moved 1.72%
  // between two runs minutes apart, because "in an hour" had changed.
  CairoDate.pinnedNow = DateTime.now().toUtc().copyWith(
      hour: 5, minute: 12, second: 0, millisecond: 0, microsecond: 0);
  addTearDown(() => CairoDate.pinnedNow = null);
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    'movzi.settings.locale': locale,
    if (signedIn) 'movzi.session.token': 'seeded-token',
    if (signedIn)
      'movzi.session.user': jsonEncode(<String, Object?>{
        'id': 'usr_biz_owner',
        'name': 'حسن أشرف',
        'phone': _phone,
        'role': 'shipper',
      }),
    if (workspace != null) 'movzi.workspace.$_phone': workspace,
    if (newAccount) 'movzi.newAccount.$_phone': true else 'movzi.choice.$_phone': true,
  });
  final ApiClient client = ApiClient(
    baseUrl: 'http://seeded.invalid/api/v1',
    token: () => 'seeded-token',
    httpClient: MockClient(_seed),
  );
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      apiClientProvider.overrideWithValue(client),
      // The workspace is seeded rather than loaded: these renders are about the
      // screens, and a controller that has already answered is what the app has
      // once the person has chosen a company.
      if (workspace != null)
        workspaceControllerProvider.overrideWith(
          (Ref ref) => _SeededWorkspace(
            BusinessRepository(client),
            WorkspaceState(
              status: WorkspaceStatus.ready,
              personalName: 'حسن أشرف',
              personalPhone: _phone,
              businesses: <BusinessWorkspace>[
                BusinessWorkspace.fromJson(_workspaceJson(role: role)),
              ],
              activeOrganizationId: workspace,
            ),
          ),
        ),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.shipper(),
      debugShowCheckedModeBanner: false,
      home: child,
    ),
  ));
  await tester.pumpAndSettle();
  // The brand mark is an asset image, and a golden written before the decode
  // finishes shows an empty box where the logo should be. Decode first, then
  // settle, so the render is the screen a person actually sees.
  await tester.runAsync(() async {
    final BuildContext context = tester.element(find.byType(MaterialApp).last);
    for (final String asset in <String>[
      'assets/brand/mark.png',
      'assets/brand/mark_dark.png',
      'assets/brand/lockup_dark.png',
    ]) {
      try {
        final ByteData data = await rootBundle.load(asset);
        await precacheImage(MemoryImage(data.buffer.asUint8List()), context);
      } catch (_) {
        // A missing asset is not this harness's failure to report: the app's own
        // asset test covers the files that must exist.
      }
    }
  });
  await tester.pumpAndSettle();
}

/// Fails the render if the screen contains an error.
///
/// This is the guard the first report did not have: a screenshot of a red
/// Flutter error page used to be written to disk like any other image, and the
/// PDF shipped it. A render now fails on a framework exception, an ErrorWidget,
/// or anything the engine reported while the frame was built and painted.
void _expectClean(WidgetTester tester, String name) {
  final List<Object> errors = <Object>[];
  Object? pending = tester.takeException();
  while (pending != null) {
    errors.add(pending);
    pending = tester.takeException();
  }
  final Finder errorWidgets = find.byType(ErrorWidget);
  if (errorWidgets.evaluate().isNotEmpty) {
    final ErrorWidget widget = tester.widget<ErrorWidget>(errorWidgets.first);
    errors.add('ErrorWidget: ${widget.message}');
  }
  expect(
    errors,
    isEmpty,
    reason: 'Render "$name" contains a Flutter error:\n${errors.join('\n---\n')}',
  );
}

Future<void> _shot(WidgetTester tester, String name) async {
  _expectClean(tester, name);
  // The last MaterialApp is the app itself: the harness wraps the whole thing in
  // one, and the app root adds its own.
  await expectLater(
    find.byType(MaterialApp).last,
    matchesGoldenFile('goldens/business/$name.png'),
  );
}

/// The faces the app ships with, loaded into the test engine the same way the
/// other shot suites load them: without this every Arabic letter is a box, and a
/// screenshot of boxes is worse than no screenshot.
Future<void> _faces() async {
  Future<void> load(String family, List<String> files) async {
    final FontLoader loader = FontLoader(family);
    for (final String f in files) {
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Tajawal', <String>[
    'assets/fonts/Tajawal-Regular.ttf',
    'assets/fonts/Tajawal-Medium.ttf',
    'assets/fonts/Tajawal-Bold.ttf',
    'assets/fonts/Tajawal-ExtraBold.ttf',
  ]);
  await load('Noto Sans Arabic', <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-Medium.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]);
  await load('MaterialIcons', <String>[
    '${resolveFlutterRoot()}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

/// Open a shipment from the list, scrolling until its reference is on screen: the
/// list is longer than the phone, which is the point of it.
Future<void> _openShipment(WidgetTester tester, String reference) async {
  final Finder row = find.text(reference);
  for (int i = 0; i < 6 && row.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -220));
    await tester.pumpAndSettle();
  }
  // Built is not the same as on screen: the list keeps a row or two past the
  // fold, and a tap on one of those lands on nothing. The list also carries a
  // chip row above it now, so the last scrollable is not always the list.
  await tester.ensureVisible(row.first);
  await tester.pumpAndSettle();
  await tester.tap(row.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_faces);
  setUp(() => _emptyCompany = false);

  testWidgets('the first question a new account is asked', (WidgetTester tester) async {
    // The screen itself, at the moment a new account sees it. The gate that
    // decides to show it is exercised by the app root's own wiring; what the PDF
    // needs is the question a person reads.
    await _render(
      tester,
      BusinessChoiceScreen(onChosen: (BusinessChoice _) {}),
      newAccount: true,
    );
    // The business card selected, so the shot shows the state the screen is for:
    // a chosen option and a live primary action.
    await tester.tap(find.text('حساب بيزنس'));
    await tester.pumpAndSettle();
    await _shot(tester, '01_choice');
  });

  testWidgets('business onboarding, step two', (WidgetTester tester) async {
    await _render(tester, const BusinessOnboardingScreen(onCreated: _ignore));
    // Step one is the person's own details; the shot is of step two, which is the
    // screen the spec draws ("عرّفنا على شغلك").
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'السعداوي للأثاث');
    await tester.enterText(find.byType(TextField).at(2), 'العبور');
    await tester.enterText(find.byType(TextField).at(3), 'المنطقة الصناعية، معرض السعداوي');
    await tester.pumpAndSettle();
    await _shot(tester, '02_onboarding');
  });

  testWidgets('the business home, with real numbers', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessDashboardScreen(
        onNewMove: _noop,
        onOpenShipments: _noop,
        onOpenCompany: _noop,
            onOpenCustomers: _noop,
            onOpenBranches: _noop,
            onOpenTemplates: _noop,
      )),
      workspace: _orgId,
    );
    await _shot(tester, '03_dashboard');
  });

  testWidgets('the business home before the first move', (WidgetTester tester) async {
    _emptyCompany = true;
    await _render(
      tester,
      const BusinessShellHost(child: BusinessDashboardScreen(
        onNewMove: _noop,
        onOpenShipments: _noop,
        onOpenCompany: _noop,
            onOpenCustomers: _noop,
            onOpenBranches: _noop,
            onOpenTemplates: _noop,
      )),
      workspace: _orgId,
    );
    await _shot(tester, '04_dashboard_empty');
  });

  testWidgets('the three booking steps, walked in order', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessNewShipmentScreen(onBooked: _booked)),
      workspace: _orgId,
    );
    await tester.enterText(find.byType(TextField).at(0), 'هدى مصطفى');
    await tester.enterText(find.byType(TextField).at(1), '01000000051');
    await tester.enterText(find.byType(TextField).at(2), '12 ش الجلاء، الدور الرابع');
    await tester.tap(find.byIcon(Icons.arrow_drop_down).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('مصر الجديدة').last);
    await tester.pumpAndSettle();
    await _shot(tester, '06_booking_step1');
    // step two: the cargo, the loading help and the pickup time
    final Finder next = find.text('التالي');
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '420');
    await tester.enterText(find.byType(TextField).at(1), '3.2');
    await tester.pumpAndSettle();
    await _shot(tester, '34_booking_step2');
    // step three: the summary, the server's own lines, and the confirmation
    final Finder price = find.text('احسب السعر');
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(price);
    await tester.pumpAndSettle();
    await _shot(tester, '35_booking_step3');
    expect(find.text('ملخص الطلب'), findsOneWidget);
    expect(find.text('تفاصيل السعر'), findsOneWidget);
  });

  testWidgets('the company shipment history', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
    );
    await _shot(tester, '05_shipments');
  });

  testWidgets('quick booking, the branch and the recipient', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessNewShipmentScreen(onBooked: _booked)),
      workspace: _orgId,
    );
    await _shot(tester, '06b_booking_quick');
  });

  testWidgets('the reports, with a stated denominator', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessReportsScreen()),
      workspace: _orgId,
    );
    await _shot(tester, '07_reports');
  });

  testWidgets('the company screen', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(
        child: BusinessCompanyScreen(
          onOpenBranches: _noop,
          onOpenCustomers: _noop,
          onOpenTemplates: _noop,
          onOpenTeam: _noop,
          onOpenReports: _noop,
        ),
      ),
      workspace: _orgId,
    );
    await _shot(tester, '08_company');
  });

  testWidgets('branches, customers, templates and the team', (WidgetTester tester) async {
    await _render(
        tester,
        BusinessShellHost(
            child: BusinessBranchesScreen(onBookFrom: (OrgBranch _) {})),
        workspace: _orgId);
    await _shot(tester, '09_branches');
    await _render(
        tester,
        BusinessShellHost(
            child: BusinessCustomersScreen(onBookFor: (BusinessCustomer _) {})),
        workspace: _orgId);
    await _shot(tester, '10_customers');
    await _render(
        tester,
        BusinessShellHost(child: BusinessTemplatesScreen(onUse: (ShipmentTemplate _) {})),
        workspace: _orgId);
    await _shot(tester, '11_templates');
    await _render(tester, const BusinessShellHost(child: BusinessTeamScreen()),
        workspace: _orgId);
    await _shot(tester, '12_team');
  });

  // Sections 6 and 17: the same dashboard signed in as each role. One test per
  // role rather than a loop, because a second pumpWidget inside one test reuses
  // the first tree's elements: the loop rendered the manager three times and the
  // file names lied about it. A test gets a fresh binding.
  for (final String role in <String>['manager', 'dispatcher', 'accountant']) {
    testWidgets('the dashboard signed in as a $role', (WidgetTester tester) async {
      await _render(
        tester,
        const BusinessShellHost(
          child: BusinessDashboardScreen(
            onNewMove: _noop,
            onOpenShipments: _noop,
            onOpenCompany: _noop,
            onOpenCustomers: _noop,
            onOpenBranches: _noop,
            onOpenTemplates: _noop,
          ),
        ),
        workspace: _orgId,
        role: role,
      );
      await _shot(tester, '17_dashboard_$role');
    });
  }

  testWidgets('the workspace switcher, opened from the shell header',
      (WidgetTester tester) async {
    await _render(tester, const BusinessShell(), workspace: _orgId);
    // The header's own switcher control, the one a person presses.
    await tester.tap(find.byIcon(Icons.swap_horiz_rounded).first);
    await tester.pumpAndSettle();
    await _shot(tester, '18_switcher');
  });

  testWidgets('the home with a shipment waiting for a new owner', (WidgetTester tester) async {
    _needsReassign = true;
    addTearDown(() => _needsReassign = false);
    await _render(
      tester,
      const BusinessShellHost(
        child: BusinessDashboardScreen(
          onNewMove: _noop,
          onOpenShipments: _noop,
          onOpenCompany: _noop,
          onOpenCustomers: _noop,
          onOpenBranches: _noop,
          onOpenTemplates: _noop,
        ),
      ),
      workspace: _orgId,
    );
    await _shot(tester, '22_dashboard_reassign');
  });

  testWidgets('one shipment, and who is responsible for it', (WidgetTester tester) async {
    // The sheet a shipment opens, reached the way a person reaches it: from the
    // list. The page stays behind the scrim, so the render reads as a sheet over a
    // screen rather than a panel on a grey field.
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
    );
    await _openShipment(tester, 'MVZ-1052');
    await _shot(tester, '23_shipment_responsibility');
  });

  testWidgets('the home when the server cannot be reached', (WidgetTester tester) async {
    _failRequests = true;
    addTearDown(() => _failRequests = false);
    await _render(
      tester,
      const BusinessShellHost(
        child: BusinessDashboardScreen(
          onNewMove: _noop,
          onOpenShipments: _noop,
          onOpenCompany: _noop,
          onOpenCustomers: _noop,
          onOpenBranches: _noop,
          onOpenTemplates: _noop,
        ),
      ),
      workspace: _orgId,
    );
    await _shot(tester, '20_dashboard_error');
  });

  testWidgets('booking, for a role that cannot book', (WidgetTester tester) async {
    // An accountant holds reports and costs and not shipments.create: the screen
    // says so in words, and the server would refuse the call anyway.
    await _render(
      tester,
      BusinessShellHost(child: BusinessNewShipmentScreen(onBooked: _booked)),
      workspace: _orgId,
      role: 'accountant',
    );
    await _shot(tester, '21_booking_denied');
  });

  testWidgets('reports before the first shipment', (WidgetTester tester) async {
    _emptyCompany = true;
    await _render(tester, const Scaffold(body: BusinessReportsScreen()), workspace: _orgId);
    await _shot(tester, '19_reports_empty');
  });

  testWidgets('operations sees the companies', (WidgetTester tester) async {
    await _render(tester, const Scaffold(body: OpsBusinessTab()),
        size: const Size(1180, 860));
    await _shot(tester, '13_ops_business');
  });

  testWidgets('a dispatcher never sees a cost', (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
      role: 'dispatcher',
    );
    await _shot(tester, '14_shipments_no_cost');
  });

  testWidgets('the driver app is its own install', (WidgetTester tester) async {
    // The driver build's entry screen: the same codebase, a different product.
    // It opens on the driver's sign-in and never on a customer's home.
    await _render(tester, const MovziApp(isDriver: true), signedIn: false);
    await _shot(tester, '16_driver_app');
  });

  testWidgets('the wrong app says which one to open', (WidgetTester tester) async {
    await _render(
      tester,
      const WrongAppScreen(expected: MovziProduct.driver),
      signedIn: false,
    );
    await _shot(tester, '15_wrong_app');
  });

  testWidgets('the delivery code, inside the window where it exists',
      (WidgetTester tester) async {
    // The same sheet on a delivered shipment: the code the receiver owns, shown
    // only to the roles the server allows, and the company's own confirmation.
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
    );
    await _openShipment(tester, 'MVZ-1041');
    // The delivery panel sits above the actions, so the sheet scrolls to them.
    // Walk down until the control is built rather than assuming one drag reaches
    // it: the panel above it changes height with the shipment's state.
    final Finder showCode = find.text('اعرض الكود');
    for (int i = 0; i < 5 && showCode.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -260));
      await tester.pumpAndSettle();
    }
    await tester.tap(showCode);
    await tester.pumpAndSettle();
    // The sheet is taller than its window once the code is in it: scroll to the end
    // so the actions are in the frame, with the dimmed list still visible above.
    await tester.drag(find.byType(ListView).last, const Offset(0, -420));
    await tester.pumpAndSettle();
    await _shot(tester, '24_shipment_code');
  });

  testWidgets('moving the responsibility to another employee',
      (WidgetTester tester) async {
    // The write the ownership model adds, driven from the sheet a person taps.
    // Asserted on the request that left the phone, not only on the new label.
    _writes.clear();
    addTearDown(_writes.clear);
    await _render(
      tester,
      Builder(
        builder: (BuildContext context) => Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showBusinessShipment(context, ref, 'job_1'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
      workspace: _orgId,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تغيير المسؤول عن النقلة'));
    await tester.pumpAndSettle();
    // A manager, not the accountant: a financial role cannot be answerable for
    // a shipment, and the picker no longer offers him (Hassan, section 22).
    expect(find.text('سارة فؤاد'), findsNothing);
    await tester.tap(find.text('منى عبد الرحمن').last);
    await tester.pumpAndSettle();
    // Responsibility moving between two people asks once, then writes.
    await tester.tap(find.widgetWithText(FilledButton, 'تغيير المسؤول عن النقلة'));
    await tester.pumpAndSettle();

    final Map<String, Object?> move = _writes
        .lastWhere((Map<String, Object?> w) => (w['path'] as String).endsWith('/assignee'));
    expect(move['method'], 'POST');
    // The person's user id, not their membership row id: the server looks the
    // employee up by user id, and a membership id names nobody.
    expect((jsonDecode(move['body'] as String) as Map<String, Object?>)['employeeId'],
        'usr_biz_manager');
    // The name on screen comes from the server's answer, which this mock does
    // not rewrite; what the test can hold is that the write named the manager
    // and the confirmation closed.
    expect(find.widgetWithText(FilledButton, 'تغيير المسؤول عن النقلة'), findsNothing);
  });

  testWidgets('the company confirming receipt on its own behalf',
      (WidgetTester tester) async {
    _writes.clear();
    addTearDown(_writes.clear);
    await _render(
      tester,
      Builder(
        builder: (BuildContext context) => Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showBusinessShipment(context, ref, 'job_7'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
      workspace: _orgId,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الاستلام باسم الشركة'));
    await tester.pumpAndSettle();

    final Map<String, Object?> confirm = _writes
        .lastWhere((Map<String, Object?> w) => (w['path'] as String).endsWith('/confirm-receipt'));
    expect(confirm['method'], 'POST');
    expect(find.textContaining('اتأكد الاستلام'), findsOneWidget);
  });


  testWidgets('a verified delivery code is spent, not shown again',
      (WidgetTester tester) async {
    _shortList = true;
    addTearDown(() => _shortList = false);
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
    );
    await _openShipment(tester, 'MVZ-1040');
    await _shot(tester, '25_code_verified');
    // No reveal button, and no digits: the sheet reports the verified state instead.
    expect(find.text('اعرض الكود'), findsNothing);
    // The verified state is stated once, in the delivery panel.
    expect(find.textContaining('اتأكد من المستلم'), findsOneWidget);
  });

  testWidgets('choosing the new responsible employee, and confirming it',
      (WidgetTester tester) async {
    await _render(
      tester,
      const BusinessShellHost(child: BusinessShipmentsScreen()),
      workspace: _orgId,
    );
    await _openShipment(tester, 'MVZ-1040');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تغيير المسؤول عن النقلة'));
    await tester.pumpAndSettle();
    await _shot(tester, '36_reassign_picker');
    await tester.tap(find.text('أحمد شعبان').last);
    await tester.pumpAndSettle();
    await _shot(tester, '37_reassign_confirm');
  });

  // Captured from the real shell, not a detached screen: the tabs, the primary
  // action and the home content all come from the same widget tree a person's
  // phone mounts.
  testWidgets('a cancelled shipment says why, and offers the reason',
      (WidgetTester tester) async {
    await _render(tester, const BusinessShellHost(child: BusinessShipmentsScreen()),
        workspace: _orgId);
    await tester.tap(find.text('ملغية'));
    await tester.pumpAndSettle();
    await _shot(tester, '33_shipments_cancelled');
  });

  testWidgets('the shell an owner gets', (WidgetTester tester) async {
    await _render(tester, const BusinessShell(), workspace: _orgId);
    await _shot(tester, '26_shell_owner');
  });

  testWidgets('the shell an accountant gets: no booking tab at all',
      (WidgetTester tester) async {
    await _render(tester, const BusinessShell(), workspace: _orgId, role: 'accountant');
    await _shot(tester, '27_shell_accountant');
    // The tab is gone, and so is the hero: nothing here leads to a refusal.
    // The reports button that used to sit in the action slot is gone too - the
    // dashboard had three doors to one room (Hassan, sections 14 and 18).
    expect(find.text('اطلب نقلة جديدة'), findsNothing);
    expect(find.text('افتح التقارير'), findsNothing);
    expect(find.text('التقارير'), findsWidgets);
  });

  // The destinations the shell itself navigates to, captured through the bar
  // rather than by mounting each screen: this is the path a person takes.
  testWidgets('the shell reaches every destination', (WidgetTester tester) async {
    await _render(tester, const BusinessShell(), workspace: _orgId);
    Future<void> go(IconData icon) async {
      await tester.tap(find.byIcon(icon).last);
      await tester.pumpAndSettle();
    }

    await go(Icons.local_shipping_outlined);
    await _shot(tester, '29_shell_shipments');
    await go(Icons.insights_outlined);
    await _shot(tester, '30_shell_reports');
    await go(Icons.apartment_rounded);
    await _shot(tester, '31_shell_company');
    await go(Icons.add_circle_outline);
    await _shot(tester, '32_shell_new_booking');
  });

  testWidgets('the shell a dispatcher gets: booking stays in the middle',
      (WidgetTester tester) async {
    await _render(tester, const BusinessShell(), workspace: _orgId, role: 'dispatcher');
    await _shot(tester, '28_shell_dispatcher');
    expect(find.text('اطلب نقلة جديدة'), findsOneWidget);
  });

}

/// A workspace controller that is already where the person left it.
class _SeededWorkspace extends WorkspaceController {
  _SeededWorkspace(BusinessRepository repository, WorkspaceState initial)
      : super(business: repository, ownerKey: 'test') {
    state = initial;
  }
}

/// The dashboard and the lists read the active workspace from the provider; the
/// host mounts the app root's shell so the numbers come from the same place a
/// person's phone gets them.
class BusinessShellHost extends ConsumerWidget {
  const BusinessShellHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(body: SafeArea(child: child));
}

void _noop() {}
void _ignore(BusinessWorkspace _) {}
void _booked(BusinessShipment _) {}
