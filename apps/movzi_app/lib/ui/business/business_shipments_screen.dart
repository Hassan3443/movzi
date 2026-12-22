import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import '../shared/movzi_search_field.dart';
import 'business_common.dart';
import 'business_shipment_detail.dart';

/// The company's shipment history (section 15).
///
/// The list is the server's: filters, search and paging all go to the endpoint,
/// which is the only place that knows which rows this person may see. A manager
/// reading it sees a dispatcher's bookings because they are the same company's;
/// nobody sees another company's.
class BusinessShipmentsScreen extends ConsumerStatefulWidget {
  const BusinessShipmentsScreen({this.onNewMove, this.refreshToken = 0, super.key});

  final VoidCallback? onNewMove;

  /// Bumped by the shell after a booking, so a list that was already built
  /// reloads instead of showing yesterday's rows.
  final int refreshToken;

  @override
  ConsumerState<BusinessShipmentsScreen> createState() => _BusinessShipmentsScreenState();
}

class _BusinessShipmentsScreenState extends ConsumerState<BusinessShipmentsScreen> {
  String _status = 'all';
  String _search = '';
  /// 'all', 'today' or 'week'. Sent to the server as a date range, because the
  /// endpoint is the only place that knows every row this person may see.
  String _period = 'all';
  String? _branchId;
  List<OrgBranch> _branches = const <OrgBranch>[];
  final TextEditingController _searchController = TextEditingController();
  String? _cursor;
  bool _busy = false;
  Object? _error;
  List<BusinessShipment> _rows = <BusinessShipment>[];
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BusinessShipmentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load(reset: true);
    }
  }

  Future<void> _loadBranches() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    try {
      final List<OrgBranch> branches =
          await ref.read(businessRepositoryProvider).branches(orgId);
      if (mounted) setState(() => _branches = branches);
    } catch (_) {
      // A list without the branch filter is still the company's list.
    }
  }

  Future<void> _load({required bool reset}) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    if (_branches.isEmpty) _loadBranches();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final DateTime now = DateTime.now();
      final DateTime start = _period == 'today'
          ? DateTime(now.year, now.month, now.day)
          : (_period == 'week' ? now.subtract(const Duration(days: 7)) : DateTime(2000));
      final ShipmentPage page = await ref.read(businessRepositoryProvider).shipments(
            orgId,
            status: _status,
            search: _search,
            branchId: _branchId,
            from: _period == 'all' ? null : start.toUtc().toIso8601String(),
            cursor: reset ? null : _cursor,
          );
      setState(() {
        _rows = reset ? page.shipments : <BusinessShipment>[..._rows, ...page.shipments];
        _cursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
        _busy = false;
      });
    } catch (error) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    final BusinessWorkspace? active = workspace.active;
    return Column(
      children: <Widget>[
        MovziPageHeader(
          title: l10n.bizShipmentsTitle,
          subtitle: active == null ? null : businessRoleLabel(l10n, active.role),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: MovziSearchField(
            controller: _searchController,
            hint: l10n.bizShipmentsSearch,
            onChanged: (String value) {
              _search = value;
              _load(reset: true);
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // Search, one row of status chips, and one door to everything else.
        // The period and the branch used to have a row of their own above the
        // list, which put seven controls and two scrollbars between the title
        // and the first shipment (Hassan, sections 14 and 18).
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            children: <Widget>[
              _filter(l10n.bizShipmentsFilterAll, 'all'),
              _filter(l10n.bizShipmentsFilterActive, 'active'),
              _filter(l10n.bizShipmentsFilterDone, 'done'),
              _filter(l10n.bizShipmentsFilterCancelled, 'cancelled'),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
                child: ActionChip(
                  avatar: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(_filtersApplied
                      ? l10n.bizShipmentsFiltersCount('$_appliedCount')
                      : l10n.bizShipmentsFilters),
                  onPressed: () => _openFilters(l10n),
                ),
              ),
            ],
          ),
        ),
        // Only what is actually applied: a chip per filter, each one a way to
        // clear it.
        if (_filtersApplied)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screen, 0, AppSpacing.screen, 0),
            child: Wrap(
              spacing: AppSpacing.xs,
              children: <Widget>[
                if (_period != 'all')
                  InputChip(
                    label: Text(_periodLabel(l10n)),
                    onDeleted: () {
                      setState(() => _period = 'all');
                      _load(reset: true);
                    },
                  ),
                if (_branchId != null)
                  InputChip(
                    label: Text(_branchName(l10n)),
                    onDeleted: () {
                      setState(() => _branchId = null);
                      _load(reset: true);
                    },
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: _error != null
                ? ListView(children: <Widget>[
                    MovziEmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: l10n.bizLoadFailed,
                      body: '$_error',
                      actionLabel: l10n.bizRetry,
                      onAction: () => _load(reset: true),
                    ),
                  ])
                : _rows.isEmpty && !_busy
                    ? ListView(children: <Widget>[
                        MovziEmptyState(
                          icon: Icons.inbox_outlined,
                          title: l10n.bizShipmentsEmpty,
                          body: l10n.bizDashboardEmptyBody,
                          actionLabel: widget.onNewMove == null
                              ? null
                              : l10n.bizDashboardEmptyAction,
                          onAction: widget.onNewMove,
                        ),
                      ])
                    : ListView.builder(
                        itemCount: _rows.length + (_hasMore ? 1 : 0),
                        itemBuilder: (BuildContext context, int i) {
                          if (i >= _rows.length) {
                            return Padding(
                              padding: const EdgeInsets.all(AppSpacing.screen),
                              child: OutlinedButton(
                                onPressed: () => _load(reset: false),
                                child: Text(l10n.bizShipmentsLoadMore),
                              ),
                            );
                          }
                          final BusinessShipment shipment = _rows[i];
                          return _ShipmentCard(
                            shipment: shipment,
                            onOpen: () async {
                              // The sheet owns cancellation now, so the list asks
                              // whether anything changed instead of assuming.
                              final bool? changed =
                                  await showBusinessShipment(context, ref, shipment.id);
                              if (changed == true) await _load(reset: true);
                            },
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  String _branchName(AppLocalizations l10n) {
    if (_branchId == null) return l10n.bizDashboardAllBranches;
    for (final OrgBranch branch in _branches) {
      if (branch.id == _branchId) return branch.name;
    }
    return l10n.bizDashboardAllBranches;
  }

  bool get _filtersApplied => _period != 'all' || _branchId != null;

  int get _appliedCount => (_period != 'all' ? 1 : 0) + (_branchId != null ? 1 : 0);

  String _periodLabel(AppLocalizations l10n) {
    switch (_period) {
      case 'today':
        return l10n.bizShipmentsPeriodToday;
      case 'week':
        return l10n.bizShipmentsPeriodWeek;
      default:
        return l10n.bizShipmentsPeriodAll;
    }
  }

  /// One sheet for everything the status chips do not cover: the period the
  /// rows fall in and the branch they left from. The choices are the server's
  /// own filters, and the sheet applies them on the way out.
  Future<void> _openFilters(AppLocalizations l10n) async {
    String period = _period;
    String? branchId = _branchId;
    final bool? apply = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l10n.bizShipmentsFilters,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.md),
                Text(l10n.bizShipmentsPeriod,
                    style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                Wrap(spacing: AppSpacing.xs, children: <Widget>[
                  for (final (String label, String value) in <(String, String)>[
                    (l10n.bizShipmentsPeriodAll, 'all'),
                    (l10n.bizShipmentsPeriodToday, 'today'),
                    (l10n.bizShipmentsPeriodWeek, 'week'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: period == value,
                      onSelected: (_) => setSheet(() => period = value),
                    ),
                ]),
                if (_branches.length > 1) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(l10n.bizShipmentsBranch,
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(spacing: AppSpacing.xs, children: <Widget>[
                    ChoiceChip(
                      label: Text(l10n.bizDashboardAllBranches),
                      selected: branchId == null,
                      onSelected: (_) => setSheet(() => branchId = null),
                    ),
                    for (final OrgBranch branch in _branches)
                      ChoiceChip(
                        label: Text(branch.name),
                        selected: branchId == branch.id,
                        onSelected: (_) => setSheet(() => branchId = branch.id),
                      ),
                  ]),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.deepGreen,
                    minimumSize: const Size.fromHeight(AppSpacing.touchMin),
                  ),
                  child: Text(l10n.bizApplyFilters),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply != true) return;
    setState(() {
      _period = period;
      _branchId = branchId;
    });
    _load(reset: true);
  }

  Widget _filter(String label, String value) {
    final bool selected = _status == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _status = value);
          _load(reset: true);
        },
      ),
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({required this.shipment, required this.onOpen});

  final BusinessShipment shipment;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onOpen,
      child: Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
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
                  // The MOVZI reference is the number support asks for; the
                  // company's own order number is the one the dispatcher knows.
                  // Both belong on the card, not one instead of the other.
                  shipment.reference,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (shipment.hasComplaint)
                const Padding(
                  padding: EdgeInsetsDirectional.only(end: AppSpacing.xxs),
                  child: Icon(Icons.report_gmailerrorred_rounded,
                      size: 18, color: AppColors.danger),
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
          const SizedBox(height: 4),
          Text(
            shipment.receiverName,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Row(
            children: <Widget>[
              const Icon(Icons.place_outlined, size: 14, color: AppColors.inkMuted),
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
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              const Icon(Icons.schedule_rounded, size: 14, color: AppColors.inkMuted),
              const SizedBox(width: 4),
              Text(
                businessDateTime(l10n, shipment.scheduledAt),
                style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
              ),
              if (shipment.driverName != null) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                const Icon(Icons.local_shipping_outlined, size: 14, color: AppColors.inkMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    shipment.driverName!,
                    style: theme.textTheme.labelSmall?.copyWith(color: AppColors.inkMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              // A shipment with no price shows no price. Saying «the cost is not
              // visible to your role» on every row of a dispatcher's list was the
              // repetition Hassan called out, and it was untrue: the row simply
              // has nothing to show.
              if (shipment.cost != null)
                BusinessMoney(
                  amount: shipment.cost,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              const Spacer(),
              // One action, worded for the state the move is in. A cancelled
              // move offers its reason, a finished one its details, and a
              // finished one the company may repeat offers that instead.
              TextButton(
                onPressed: onOpen,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                ),
                child: Text(_actionLabel(l10n, shipment)),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  String _actionLabel(AppLocalizations l10n, BusinessShipment shipment) {
    if (shipment.status == 'cancelled') return l10n.bizShipmentViewCancelReason;
    if (shipment.isActive) return l10n.bizShipmentTrack;
    return l10n.bizShipmentViewDetails;
  }
}
