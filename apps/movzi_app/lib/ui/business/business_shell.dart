import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/business.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/destination_bar.dart';
import 'business_company_screen.dart';
import 'business_dashboard_screen.dart';
import 'business_management_screens.dart';
import 'business_new_shipment_screen.dart';
import 'business_reports_screen.dart';
import 'business_shipments_screen.dart';
import 'business_switcher.dart';

/// The business app's five destinations (section 8).
///
/// Home, shipments, new, reports, company - with the booking action in the
/// middle wearing the brand's lime, because a dispatcher opens this app to book
/// and to watch, and everything else is secondary. On a wide window the shared
/// shell turns the same five into a side rail.
class BusinessShell extends ConsumerStatefulWidget {
  const BusinessShell({super.key});

  @override
  ConsumerState<BusinessShell> createState() => _BusinessShellState();
}

class _BusinessShellState extends ConsumerState<BusinessShell> {
  int _page = 0;
  int _shipmentsToken = 0;

  /// A booking started from somewhere other than the booking tab: a branch, a
  /// template, a customer. The shell carries the seed to the booking screen and
  /// bumps the counter so the screen is rebuilt with it.
  String? _seedBranchId;
  String? _seedTemplateId;
  String? _seedCustomerId;
  int _bookSeed = 0;

  /// Open the booking screen already knowing what the person chose to book from.
  void _startBooking({String? branchId, String? templateId, String? customerId}) {
    setState(() {
      _seedBranchId = branchId;
      _seedTemplateId = templateId;
      _seedCustomerId = customerId;
      _bookSeed += 1;
      _page = indexOf('new');
    });
  }

  void _go(int index) => setState(() => _page = index);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    final BusinessWorkspace? active = workspace.active;
    if (active == null) {
      // The workspace was revoked or the list is reloading. The switcher's own
      // load drops a company the person is no longer in, so this is a real
      // state and not an error: the app waits for the next workspace rather
      // than showing one company's data under another's name.
      return const Center(child: CircularProgressIndicator());
    }
    // Hassan, section 1: a role is never offered an action the server will
    // refuse. The shell is where that rule bites hardest, because a tab is a
    // standing offer: an accountant whose app shows a lime booking tab will
    // press it, and land on a permission screen. So the five destinations are
    // filtered by the same capability list the server checks, and a role that
    // cannot book gets four tabs with no primary action among them.
    bool can(String capability) => active.can(capability);
    final List<(String, Destination)> entries = <(String, Destination)>[
      (
        'home',
        (
          icon: Icons.dashboard_outlined,
          label: l10n.bizNavHome,
          screen: BusinessDashboardScreen(
            onNewMove: () => _go(indexOf('new')),
            onOpenShipments: () => _go(indexOf('shipments')),
            onOpenCompany: () => _go(indexOf('company')),
            onOpenReports: () => _go(indexOf('reports')),
            onOpenCustomers: () => _open(BusinessCustomersScreen(
                  onBookFor: (BusinessCustomer customer) =>
                      _startBooking(customerId: customer.id),
                )),
            onOpenBranches: () => _open(BusinessBranchesScreen(
                  onBookFrom: (OrgBranch branch) => _startBooking(branchId: branch.id),
                )),
            onOpenTemplates: () => _open(BusinessTemplatesScreen(
                  onUse: (ShipmentTemplate template) =>
                      _startBooking(templateId: template.id),
                )),
          ),
        )
      ),
      if (can('shipments.view'))
        (
          'shipments',
          (
            icon: Icons.local_shipping_outlined,
            label: l10n.bizNavShipments,
            screen: BusinessShipmentsScreen(
              onNewMove: can('shipments.create') ? () => _go(indexOf('new')) : null,
              refreshToken: _shipmentsToken,
            ),
          )
        ),
      if (can('shipments.create'))
        (
          'new',
          (
            icon: Icons.add_circle_outline,
            label: l10n.bizNavNew,
            screen: BusinessNewShipmentScreen(
              key: ValueKey<int>(_bookSeed),
              initialBranchId: _seedBranchId,
              initialTemplateId: _seedTemplateId,
              initialCustomerId: _seedCustomerId,
              onBooked: (BusinessShipment shipment) {
                setState(() {
                  _shipmentsToken += 1;
                  _page = indexOf('shipments');
                });
              },
            ),
          )
        ),
      if (can('reports.view'))
        (
          'reports',
          (icon: Icons.insights_outlined, label: l10n.bizNavReports, screen: const BusinessReportsScreen())
        ),
      if (can('org.view'))
        (
          'company',
          (
            icon: Icons.apartment_rounded,
            label: l10n.bizNavCompany,
            screen: BusinessCompanyScreen(
              onOpenBranches: () => _open(BusinessBranchesScreen(
                    onBookFrom: (OrgBranch branch) => _startBooking(branchId: branch.id),
                  )),
              onOpenCustomers: () => _open(BusinessCustomersScreen(
                    onBookFor: (BusinessCustomer customer) =>
                        _startBooking(customerId: customer.id),
                  )),
              onOpenTemplates: () => _open(BusinessTemplatesScreen(
                    onUse: (ShipmentTemplate template) =>
                        _startBooking(templateId: template.id),
                  )),
              onOpenTeam: () => _open(const BusinessTeamScreen()),
              onOpenReports: () => _go(indexOf('reports')),
            ),
          )
        ),
    ];
    final List<Destination> pages = <Destination>[for (final (_, d) in entries) d];
    // A role change can leave the remembered page past the end of the new list.
    final int page = _page < pages.length ? _page : 0;
    final int newIndex = indexOf('new');
    return DestinationShell(
      index: page,
      // Only a role that can book gets a primary destination: the middle tab
      // wears the brand's lime as an action, and there is no action here for a
      // role the server would refuse.
      highlightIndex: newIndex >= 0 ? newIndex : null,
      select: _go,
      pages: pages,
    );
  }

  /// The tab a name refers to, or -1 when this role does not have it. Every
  /// callback goes through this, so a hidden destination can never be reached
  /// by a button that outlived it.
  int indexOf(String id) {
    final WorkspaceState workspace = ref.read(workspaceControllerProvider);
    final BusinessWorkspace? active = workspace.active;
    bool can(String capability) => active?.can(capability) ?? false;
    final List<String> ids = <String>[
      'home',
      if (can('shipments.view')) 'shipments',
      if (can('shipments.create')) 'new',
      if (can('reports.view')) 'reports',
      if (can('org.view')) 'company',
    ];
    final int at = ids.indexOf(id);
    return at < 0 ? 0 : at;
  }

  void _open(Widget screen) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

/// The account screen's door into a company, and the switcher itself.
Future<void> openBusinessSwitcher(BuildContext context, WidgetRef ref) =>
    showBusinessSwitcher(context, ref);
