import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_empty_state.dart';
import 'business_common.dart';
import 'business_shipment_detail.dart';
import 'business_switcher.dart';

/// The business home (section 7).
///
/// Every number here was counted by the server from the company's own rows a
/// moment ago. Nothing is cached across a workspace switch: the screen is keyed
/// by the organization id, so switching company throws this state away rather
/// than showing one company's totals under another's name.
class BusinessDashboardScreen extends ConsumerStatefulWidget {
  const BusinessDashboardScreen({
    required this.onNewMove,
    required this.onOpenShipments,
    this.onOpenReports,
    required this.onOpenCompany,
    required this.onOpenCustomers,
    required this.onOpenBranches,
    required this.onOpenTemplates,
    super.key,
  });

  final VoidCallback onNewMove;
  final VoidCallback onOpenShipments;
  final VoidCallback? onOpenReports;
  final VoidCallback onOpenCompany;
  final VoidCallback onOpenCustomers;
  final VoidCallback onOpenBranches;
  final VoidCallback onOpenTemplates;

  @override
  ConsumerState<BusinessDashboardScreen> createState() => _BusinessDashboardScreenState();
}

class _BusinessDashboardScreenState extends ConsumerState<BusinessDashboardScreen> {
  Future<BusinessDashboard>? _future;
  String? _branchId;
  String? _loadedFor;
  List<OrgBranch> _branches = const <OrgBranch>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final WorkspaceState workspace = ref.read(workspaceControllerProvider);
    final String? orgId = workspace.activeOrganizationId;
    if (orgId == null) return;
    if (_loadedFor != orgId) {
      _loadedFor = orgId;
      _branchId = null;
      _branches = const <OrgBranch>[];
    }
    final Future<BusinessDashboard> future =
        ref.read(businessRepositoryProvider).dashboard(orgId, branchId: _branchId);
    // The FutureBuilder shows this failure as an error state; `ignore()` keeps the
    // same failure from also escaping as an unhandled exception between the moment
    // the request is made and the moment the frame attaches a listener.
    future.ignore();
    setState(() {
      _future = future;
    });
    try {
      final List<OrgBranch> branches = await ref.read(businessRepositoryProvider).branches(orgId);
      if (mounted) setState(() => _branches = branches);
    } catch (_) {
      // The branch filter is a convenience: a home that shows every branch is
      // still correct when the list of branches cannot be read.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    final BusinessWorkspace? active = workspace.active;
    if (active == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: <Widget>[
          BusinessHeaderCard(
            workspace: active,
            onSwitch: () => showBusinessSwitcher(context, ref),
            branchLabel: _branchLabel(l10n),
            // A labelled control, not a bare icon: the branch filter used to be an
            // unexplained slider glyph, and the only way to learn what it did was
            // to tap it.
            trailing: _branches.length > 1
                ? PopupMenuButton<String?>(
                    onSelected: (String? value) {
                      setState(() => _branchId = value);
                      _load();
                    },
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<String?>>[
                      PopupMenuItem<String?>(value: null, child: Text(l10n.bizDashboardAllBranches)),
                      for (final OrgBranch branch in _branches)
                        PopupMenuItem<String?>(value: branch.id, child: Text(branch.name)),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.lime.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.lime.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            l10n.bizDashboardBranchFilter,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: AppColors.lime, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.expand_more_rounded,
                              size: 16, color: AppColors.lime),
                        ],
                      ),
                    ),
                  )
                : null,
          ),
          FutureBuilder<BusinessDashboard>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<BusinessDashboard> snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: MovziEmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: l10n.bizLoadFailed,
                    // What the person can do, not what the stack said. The error
                    // object belongs in the log, not on the screen.
                    body: l10n.bizLoadFailedBody,
                    actionLabel: l10n.bizRetry,
                    onAction: _load,
                  ),
                );
              }
              final BusinessDashboard? data = snapshot.data;
              if (data == null) {
                return const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (data.isEmpty) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    MovziEmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: l10n.bizDashboardEmptyTitle,
                      body: l10n.bizDashboardEmptyBody,
                      actionLabel: _can('shipments.create') ? l10n.bizDashboardEmptyAction : null,
                      onAction: _can('shipments.create') ? widget.onNewMove : null,
                    ),
                    // The three things a new company can do before it books, each
                    // only where the role may do it: no setup wall in front of the
                    // first shipment.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          if (_can('customers.view'))
                            OutlinedButton.icon(
                              onPressed: widget.onOpenCustomers,
                              icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                              label: Text(l10n.bizEmptyAddCustomer),
                            ),
                          if (_can('templates.view'))
                            OutlinedButton.icon(
                              onPressed: widget.onOpenTemplates,
                              icon: const Icon(Icons.inventory_2_outlined, size: 18),
                              label: Text(l10n.bizEmptyCreateTemplate),
                            ),
                          if (_can('branches.view'))
                            OutlinedButton.icon(
                              onPressed: widget.onOpenBranches,
                              icon: const Icon(Icons.storefront_outlined, size: 18),
                              label: Text(l10n.bizDashboardQuickBranches),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return _home(context, l10n, data, active);
            },
          ),
        ],
      ),
    );
  }

  /// The home, assembled in the order this role works in.
  ///
  /// Hassan, section 1: one screen for every role is why an accountant was shown
  /// a booking button. The parts are shared, the order is the role's: an owner
  /// reads the company's day top-down, a manager reads what needs a decision, a
  /// dispatcher lives in the live list, and an accountant starts at the money
  /// and ends at the reports.
  Widget _home(
    BuildContext context,
    AppLocalizations l10n,
    BusinessDashboard data,
    BusinessWorkspace active,
  ) {
    final List<String> order = switch (active.role) {
      'manager' => <String>['surface', 'attention', 'active', 'actions'],
      'dispatcher' => <String>['surface', 'active', 'attention', 'actions'],
      'accountant' => <String>['surface', 'actions', 'attention', 'active'],
      _ => <String>['surface', 'actions', 'attention', 'active'],
    };
    final Map<String, Widget> parts = <String, Widget>{
      'surface': _performanceSurface(context, l10n, data),
      'actions': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _primaryAction(context, l10n),
          // A shipment whose responsible employee lost access is not an error,
          // it is work waiting for a decision, and it sits with the actions.
          if (data.reassignmentCount > 0 && active.can('shipments.reassign'))
            _reassignmentAlert(context, l10n, data),
          _quickActions(context, l10n),
        ],
      ),
      'attention': data.attention.isEmpty
          ? const SizedBox.shrink()
          : _attention(context, l10n, data),
      'active': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          BusinessSection(
            title: l10n.bizDashboardActive,
            action: TextButton(
              onPressed: widget.onOpenShipments,
              child: Text(l10n.bizShipmentsTitle),
            ),
          ),
          if (data.activeShipments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: Text(
                l10n.bizShipmentsEmpty,
                style: const TextStyle(color: AppColors.inkMuted),
              ),
            ),
          for (final BusinessShipment shipment in data.activeShipments)
            _ShipmentRow(shipment: shipment, onOpen: widget.onOpenShipments),
        ],
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[for (final String key in order) parts[key]!],
    );
  }

  /// The branded surface the home opens with.
  ///
  /// Completed spending and expected spending are two different facts, so they
  /// are two different lines: the big number is money the company has already
  /// paid for finished moves, and the estimate below it is what the live moves
  /// are expected to cost. Adding them would invent spending that has not
  /// happened. A role without the cost capability gets the same surface carrying
  /// the operational counts, not a tile with a dash in it.
  Widget _performanceSurface(
      BuildContext context, AppLocalizations l10n, BusinessDashboard data) {
    final BusinessToday today = data.today;
    final bool seesMoney = _can('shipments.costs');
    final int? estimate = today.estimatedActiveCost;
    final ThemeData theme = Theme.of(context);
    final TextStyle onGreen = theme.textTheme.labelSmall!
        .copyWith(color: Colors.white.withValues(alpha: 0.72), fontWeight: FontWeight.w600);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(l10n.bizHomeTodaySummary,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
              const Spacer(),
              // The period is stated, not implied: these numbers are Cairo's
              // today for the branch in the header.
              Text(businessDate(l10n, today.day ?? DateTime.now()),
                  style: onGreen.copyWith(color: Colors.white.withValues(alpha: 0.62))),
            ],
          ),
          if (seesMoney) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.bizHomeSpentToday, style: onGreen),
            const SizedBox(height: 2),
            BusinessMoney(
              amount: today.spent,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (estimate != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.trending_up_rounded,
                        size: 14, color: Colors.white.withValues(alpha: 0.62)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        l10n.bizHomeEstimatedActive,
                        style: onGreen.copyWith(color: Colors.white.withValues(alpha: 0.62)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    BusinessMoney(
                      amount: estimate,
                      style: onGreen.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Divider(
                height: 1, thickness: 1, color: Colors.white.withValues(alpha: 0.14)),
          ),
          // Compact operational counts under the money, or the surface's whole
          // content when the role cannot see costs.
          Row(
            children: <Widget>[
              _surfaceStat(l10n.bizDashboardTotalShipments, '${today.shipments}',
                  Icons.local_shipping_outlined, seesMoney),
              _surfaceStat(l10n.bizDashboardInProgress, '${today.inProgress}',
                  Icons.pending_actions_outlined, seesMoney),
              _surfaceStat(l10n.bizDashboardDelivered, '${today.delivered}',
                  Icons.task_alt_rounded, seesMoney),
            ],
          ),
        ],
      ),
    );
  }

  Widget _surfaceStat(String label, String value, IconData icon, bool compact) {
    final ThemeData theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: compact ? 13 : 15, color: Colors.white.withValues(alpha: 0.62)),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72), fontSize: compact ? 11 : 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: (compact ? theme.textTheme.titleMedium : theme.textTheme.headlineSmall)
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  String? _branchLabel(AppLocalizations l10n) {
    if (_branchId == null) return l10n.bizDashboardAllBranches;
    for (final OrgBranch branch in _branches) {
      if (branch.id == _branchId) return branch.name;
    }
    return l10n.bizDashboardAllBranches;
  }

  /// The capabilities the server granted this person in this company. Every action
  /// on this screen is decided here, from one list, so a role is never offered
  /// something the server will refuse.
  bool _can(String capability) =>
      ref.watch(workspaceControllerProvider).active?.can(capability) ?? false;

  Widget _primaryAction(BuildContext context, AppLocalizations l10n) {
    // Hassan, section 1: a role that cannot book does not get a booking button. The
    // permission-denied screen is a fallback for deep links, not a journey.
    // The accountant and any other non-booking role gets the one action its
    // work starts from instead: the reports it reconciles against. Same slot,
    // same weight, no button the server would refuse.
    final bool books = _can('shipments.create');
    // A role that does not book gets no button here at all. It used to get a
    // reports button in this slot as well as the reports shortcut below and the
    // reports tab in the bar: three doors to one room (Hassan, sections 14 and
    // 18). The shortcut and the tab are enough.
    if (!books) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
      // Tonal, not lime: the persistent bar already carries the one prominent
      // booking action, and two lime buttons on one screen compete.
      child: FilledButton.icon(
        onPressed: widget.onNewMove,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text(l10n.bizDashboardNewMove),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.greenTint,
          foregroundColor: AppColors.deepGreen,
          elevation: 0,
          minimumSize: const Size.fromHeight(46),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _reassignmentAlert(
    BuildContext context,
    AppLocalizations l10n,
    BusinessDashboard data,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.sm, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.dangerTint,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.person_off_outlined, color: AppColors.danger, size: 20),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                data.reassignmentCount == 1
                    ? l10n.bizDashboardReassignAlertOne
                    : l10n.bizDashboardReassignAlert('${data.reassignmentCount}'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            TextButton(
              onPressed: data.reassignmentIds.isEmpty
                  ? null
                  : () => showBusinessShipment(context, ref, data.reassignmentIds.first),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                foregroundColor: AppColors.danger,
              ),
              child: Text(l10n.bizDashboardReassignAction),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metrics(BuildContext context, AppLocalizations l10n, BusinessDashboard data) {
    final BusinessToday today = data.today;
    // Two financial facts, kept apart: what the company actually paid for
    // completed moves, and what the live ones are expected to cost. Folding the
    // second into the first would invent spending that has not happened.
    final int? estimate = today.estimatedActiveCost;
    final bool seesMoney = _can('shipments.costs');
    final Widget total = BusinessMetric(
      label: l10n.bizDashboardTotalShipments,
      value: '${today.shipments}',
      icon: Icons.local_shipping_outlined,
    );
    final Widget progress = BusinessMetric(
      label: l10n.bizDashboardInProgress,
      value: '${today.inProgress}',
      tone: AppColors.warning,
      icon: Icons.pending_actions_outlined,
    );
    final Widget delivered = BusinessMetric(
      label: l10n.bizDashboardDelivered,
      value: '${today.delivered}',
      tone: AppColors.success,
      icon: Icons.task_alt_rounded,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      child: Column(
        children: <Widget>[
          if (seesMoney) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(child: total),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: progress),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: <Widget>[
                Expanded(child: delivered),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: BusinessMetric(
                    label: l10n.bizDashboardSpentActual,
                    money: today.spent,
                    icon: Icons.receipt_long_outlined,
                  ),
                ),
              ],
            ),
            if (estimate != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.info_outline_rounded,
                        size: 14, color: AppColors.inkMuted),
                    const SizedBox(width: 4),
                    Text(
                      '${l10n.bizDashboardEstimated}: ',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                    BusinessMoney(
                      amount: estimate,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.inkMuted, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ] else
            // No money card at all for a role without the capability: not a tile
            // holding a dash, and not a sentence explaining what it is missing.
            Row(
              children: <Widget>[
                Expanded(child: total),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: progress),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: delivered),
              ],
            ),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context, AppLocalizations l10n) {
    final List<(IconData, String, VoidCallback)> actions = <(IconData, String, VoidCallback)>[
      if (_can('shipments.create'))
        (Icons.repeat_rounded, l10n.bizDashboardQuickRepeat, widget.onOpenShipments),
      if (_can('customers.view'))
        (Icons.people_outline, l10n.bizDashboardQuickCustomers, widget.onOpenCustomers),
      if (_can('branches.view'))
        (Icons.storefront_outlined, l10n.bizDashboardQuickBranches, widget.onOpenBranches),
      if (_can('templates.view'))
        (Icons.inventory_2_outlined, l10n.bizDashboardQuickTemplates, widget.onOpenTemplates),
      // The accountant's shortcuts are the reports it reconciles against, not
      // booking shortcuts it cannot use.
      if (!_can('shipments.create') && _can('reports.view') && widget.onOpenReports != null)
        (Icons.insights_outlined, l10n.bizNavReports, widget.onOpenReports!),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < actions.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: InkWell(
                onTap: actions[i].$3,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: <Widget>[
                      Icon(actions[i].$1, size: 20, color: AppColors.deepGreen),
                      const SizedBox(height: 4),
                      Text(
                        actions[i].$2,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: AppColors.deepGreen, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _attention(BuildContext context, AppLocalizations l10n, BusinessDashboard data) {
    return BusinessSection(
      title: l10n.bizDashboardAttention,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: Column(
          children: <Widget>[
            for (final AttentionItem item in data.attention.take(4))
              _attentionRow(context, l10n, item),
          ],
        ),
      ),
    );
  }

  /// One thing that wants a person. A complaint is not the same weight of problem
  /// as a booking that is simply coming up, so they do not wear the same colour:
  /// an ordinary scheduled move is information, a delayed one is a warning, a
  /// complaint is a fault.
  Widget _attentionRow(BuildContext context, AppLocalizations l10n, AttentionItem item) {
    final (Color tone, IconData icon) = switch (item.kind) {
      'complaint' => (AppColors.danger, Icons.report_gmailerrorred_rounded),
      'delayed' => (AppColors.warning, Icons.schedule_rounded),
      'info_request' => (AppColors.greenMid, Icons.help_outline_rounded),
      _ => (AppColors.inkMuted, Icons.event_available_rounded),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xxs),
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpacing.xs, 6, 6, 6),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: tone, size: 18),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '${_attentionLabel(l10n, item.kind)} · ${item.reference}',
              style: TextStyle(color: tone, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            // The action says what it does. «افتح» on five different rows told a
            // person nothing about which of them wants a decision.
            onPressed: () => showBusinessShipment(context, ref, item.shipmentId),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              foregroundColor: tone,
            ),
            child: Text(_attentionAction(l10n, item.kind)),
          ),
        ],
      ),
    );
  }

  String _attentionAction(AppLocalizations l10n, String kind) {
    switch (kind) {
      case 'complaint':
        return l10n.bizAttentionReviewComplaint;
      case 'delayed':
        return l10n.bizAttentionFollowDelay;
      case 'reassignment':
        return l10n.bizAttentionAssign;
      case 'info_request':
        return l10n.bizAttentionAnswer;
      default:
        return l10n.bizAttentionViewShipment;
    }
  }

  String _attentionLabel(AppLocalizations l10n, String kind) {
    switch (kind) {
      case 'delayed':
        return l10n.bizAttentionDelayed;
      case 'scheduled':
        return l10n.bizAttentionScheduled;
      case 'complaint':
        return l10n.bizAttentionComplaint;
      case 'info_request':
        return l10n.bizAttentionInfo;
      case 'reassignment':
        return l10n.bizAttentionReassign;
      default:
        return kind;
    }
  }
}

/// One live shipment on the home: what it is, where it goes, who has it, what it
/// costs and the way in to it.
class _ShipmentRow extends StatelessWidget {
  const _ShipmentRow({required this.shipment, required this.onOpen});

  final BusinessShipment shipment;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(
          AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  shipment.reference,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              BusinessStatusChip(status: shipment.status),
            ],
          ),
          if (shipment.orderRef?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${l10n.bizShipmentOrderRef}: ${shipment.orderRef}',
                style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            shipment.receiverName,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Row(
            children: <Widget>[
              Icon(Icons.place_outlined, size: 14, color: AppColors.inkMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  <String>[
                    if (shipment.branchName != null) shipment.branchName!,
                    if (shipment.dropoffArea != null) shipment.dropoffArea!,
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(Icons.local_shipping_outlined,
                  size: 14, color: AppColors.inkMuted.withValues(alpha: .8)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  shipment.driverName ?? l10n.bizShipmentsFindingDriver,
                  style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (shipment.isActive)
                Text(
                  businessDateTime(l10n, shipment.scheduledAt),
                  style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              if (shipment.cost != null)
                BusinessMoney(
                  amount: shipment.cost,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              const Spacer(),
              TextButton(
                onPressed: onOpen,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                ),
                child: Text(l10n.bizShipmentTrack),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
