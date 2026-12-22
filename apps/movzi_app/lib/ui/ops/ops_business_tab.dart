import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../business/business_common.dart';
import 'ops_common.dart';
import '../shared/movzi_empty_state.dart';

/// Operations: the Business section (section 19).
///
/// A company is a queue item here, not a customer record: the desk needs to see
/// who it is, who owns it, how much it moves, and whether anything is on fire.
/// The company's private customer directory is deliberately absent, and the only
/// write this screen offers is suspend/restore with a reason, which the server
/// records in the company's own audit trail.
class OpsBusinessTab extends ConsumerStatefulWidget {
  const OpsBusinessTab({super.key});

  @override
  ConsumerState<OpsBusinessTab> createState() => _OpsBusinessTabState();
}

class _OpsBusinessTabState extends ConsumerState<OpsBusinessTab> {
  List<Map<String, Object?>> _rows = const <Map<String, Object?>>[];
  bool _busy = false;
  Object? _error;
  String _search = '';
  String _status = 'all';
  String _category = 'all';
  Map<String, Object?>? _metrics;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Map<String, Object?> json = await ref.read(apiClientProvider).get(
            '/ops/businesses',
            query: <String, String>{
              if (_search.isNotEmpty) 'q': _search,
              if (_status != 'all') 'status': _status,
              if (_category != 'all') 'category': _category,
            },
          );
      final List<Object?> raw = (json['businesses'] as List<Object?>?) ?? const <Object?>[];
      setState(() {
        _rows = raw.whereType<Map<String, Object?>>().toList(growable: false);
        _metrics = json['metrics'] is Map
            ? (json['metrics'] as Map).cast<String, Object?>()
            : null;
      });
    } catch (error) {
      setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(String id, bool suspend) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController reason = TextEditingController();
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(suspend ? l10n.opsBusinessSuspend : l10n.opsBusinessRestore),
        content: suspend
            ? TextField(
                controller: reason,
                decoration: InputDecoration(labelText: l10n.opsBusinessReason),
              )
            : Text(l10n.opsBusinessRestoreBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(suspend ? l10n.opsBusinessSuspend : l10n.opsBusinessRestore),
          ),
        ],
      ),
    );
    if (go != true) return;
    try {
      if (suspend) {
        await ref.read(apiClientProvider).post(
              '/ops/businesses/$id/suspend',
              body: <String, Object?>{'reason': reason.text.trim()},
            );
      } else {
        await ref.read(apiClientProvider).post('/ops/businesses/$id/restore');
      }
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  String _date(AppLocalizations l10n, Object? raw) {
    final DateTime? at = DateTime.tryParse('${raw ?? ''}');
    return at == null ? '—' : businessDate(l10n, at);
  }

  /// The desk's own numbers: how many companies exist, how many are running, how
  /// many are stopped, and how many arrived in the last thirty days. They are the
  /// server's counts over every company, not over the filtered page.
  Widget _metricsRow(BuildContext context, AppLocalizations l10n) {
    final Map<String, Object?> m = _metrics ?? const <String, Object?>{};
    int n(String key) => (m[key] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Row(
        children: <Widget>[
          Expanded(
            child: BusinessMetric(
              label: l10n.opsBusinessTotal,
              value: '${n('total')}',
              icon: Icons.apartment_rounded,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: BusinessMetric(
              label: l10n.opsBusinessActiveCount,
              value: '${n('active')}',
              tone: AppColors.success,
              icon: Icons.check_circle_outline_rounded,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: BusinessMetric(
              label: l10n.opsBusinessSuspendedCount,
              value: '${n('suspended')}',
              tone: AppColors.danger,
              icon: Icons.pause_circle_outline_rounded,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: BusinessMetric(
              label: l10n.opsBusinessNew,
              value: '${n('newInPeriod')}',
              icon: Icons.fiber_new_rounded,
            ),
          ),
        ],
      ),
    );
  }

  /// One company, in full, with the administrative actions kept inside it: the
  /// suspension of an account is not a routine button on a row.
  Future<void> _details(BuildContext context, AppLocalizations l10n, Map<String, Object?> row) async {
    final Map<String, Object?> owner =
        row['owner'] is Map ? (row['owner'] as Map).cast<String, Object?>() : const <String, Object?>{};
    final bool suspended = row['status'] == 'suspended';
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('${row['name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (String label, String value) in <(String, String)>[
                (l10n.opsBusinessCategory, businessCategoryLabel(l10n, row['category'] as String?)),
                (l10n.opsBusinessOwner, '${owner['name'] ?? '—'}'),
                (l10n.opsBusinessOwner, businessPhone('${owner['phone'] ?? ''}')),
                (l10n.opsBusinessStatus, suspended ? l10n.opsBusinessSuspended : l10n.opsBusinessActive),
                (l10n.opsBusinessRegistered, _date(l10n, row['createdAt'])),
                (l10n.bizNavBranches,
                    businessCountLabel(l10n, BusinessCount.branches, (row['branches'] as num?)?.toInt() ?? 0)),
                (l10n.opsBusinessTeam,
                    businessCountLabel(l10n, BusinessCount.members, (row['members'] as num?)?.toInt() ?? 0)),
                (l10n.opsBusinessShipments,
                    businessCountLabel(l10n, BusinessCount.shipments, (row['shipments'] as num?)?.toInt() ?? 0)),
                if (row['statusReason'] != null) (l10n.opsBusinessReason, '${row['statusReason']}'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 120,
                        child: Text(label,
                            style: const TextStyle(color: AppColors.inkMuted, fontSize: 13)),
                      ),
                      Expanded(child: Text(value)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          // The administrative action lives here, behind a confirmation and a
          // reason, and its label says which way it goes.
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _decide('${row['id']}', !suspended);
            },
            style: TextButton.styleFrom(
                foregroundColor: suspended ? AppColors.deepGreen : AppColors.danger),
            child: Text(suspended ? l10n.opsBusinessRestore : l10n.opsBusinessSuspend),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_busy && _rows.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _rows.isEmpty) {
      return MovziEmptyState(
        icon: Icons.cloud_off_rounded,
        title: l10n.bizLoadFailed,
        body: l10n.retry,
        actionLabel: l10n.retry,
        onAction: _load,
      );
    }
    final double width = MediaQuery.sizeOf(context).width;
    final bool desk = width >= 900;
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _rows.isEmpty
                    ? l10n.opsBusinessEmpty
                    : l10n.opsBusinessCount('${_rows.length}'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.opsBusinessIntro,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.inkMuted, height: 1.5),
              ),
            ],
          ),
        ),
        _metricsRow(context, l10n),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: TextField(
            decoration: InputDecoration(
              hintText: l10n.opsBusinessSearch,
              prefixIcon: const Icon(Icons.search_rounded),
            ),
            onSubmitted: (String value) {
              _search = value.trim();
              _load();
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        // Status and category, both the server's filters.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              for (final (String label, String value) in <(String, String)>[
                (l10n.opsBusinessAll, 'all'),
                (l10n.opsBusinessActive, 'active'),
                (l10n.opsBusinessSuspended, 'suspended'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _status == value,
                  onSelected: (_) {
                    setState(() => _status = value);
                    _load();
                  },
                ),
              for (final (String label, String value) in <(String, String)>[
                (l10n.opsBusinessCategory, 'all'),
                (l10n.bizCatFurniture, 'furniture'),
                (l10n.bizCatAppliances, 'appliances'),
                (l10n.bizCatOther, 'other'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _category == value,
                  onSelected: (_) {
                    setState(() => _category = value);
                    _load();
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (_rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: MovziEmptyState(
              icon: Icons.apartment_rounded,
              title: l10n.opsBusinessEmpty,
              body: l10n.opsBusinessIntro,
            ),
          )
        else if (desk)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: OpsTable(
              columns: <OpsColumn>[
                OpsColumn(l10n.opsBusinessCompany, 3),
                OpsColumn(l10n.opsBusinessCategory, 2),
                OpsColumn(l10n.opsBusinessOwner, 3),
                OpsColumn(l10n.bizNavBranches, 1, align: TextAlign.end),
                OpsColumn(l10n.opsBusinessTeam, 1, align: TextAlign.end),
                OpsColumn(l10n.opsBusinessShipments, 1, align: TextAlign.end),
                OpsColumn(l10n.opsBusinessRegistered, 2),
                OpsColumn(l10n.opsBusinessStatus, 2),
                OpsColumn(l10n.opsBusinessActions, 2, align: TextAlign.end),
              ],
              rows: <List<Widget>>[
                for (final Map<String, Object?> row in _rows)
                  <Widget>[
                    Text('${row['name']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(businessCategoryLabel(l10n, row['category'] as String?)),
                    Text(
                      row['owner'] is Map
                          ? '${(row['owner'] as Map)['name'] ?? ''}'
                          : '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text('${(row['branches'] as num?)?.toInt() ?? 0}'),
                    Text('${(row['members'] as num?)?.toInt() ?? 0}'),
                    Text('${(row['shipments'] as num?)?.toInt() ?? 0}'),
                    Text(_date(l10n, row['createdAt'])),
                    BusinessTag(
                      label: row['status'] == 'suspended'
                          ? l10n.opsBusinessSuspended
                          : l10n.opsBusinessActive,
                      tone: row['status'] == 'suspended'
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                    // The routine action is looking, not stopping.
                    TextButton(
                      onPressed: () => _details(context, l10n, row),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: Text(l10n.opsBusinessDetails),
                    ),
                  ],
              ],
              onRowTap: (int index) => _details(context, l10n, _rows[index]),
            ),
          )
        else
          BusinessListCard(
            children: <Widget>[
              for (final Map<String, Object?> row in _rows)
                BusinessRow(
                  icon: Icons.apartment_rounded,
                  tone: row['status'] == 'suspended' ? AppColors.danger : AppColors.deepGreen,
                  title: '${row['name']}',
                  subtitle: <String>[
                    businessCategoryLabel(l10n, row['category'] as String?),
                    if (row['area'] != null) '${row['area']}',
                    if (row['owner'] is Map && (row['owner'] as Map)['phone'] != null)
                      businessPhone('${(row['owner'] as Map)['phone']}'),
                  ].join(' · '),
                  detail: <String>[
                    if (row['branches'] != null)
                      businessCountLabel(
                          l10n, BusinessCount.branches, (row['branches'] as num).toInt()),
                    if (row['members'] != null)
                      businessCountLabel(
                          l10n, BusinessCount.members, (row['members'] as num).toInt()),
                    if (row['shipments'] != null)
                      businessCountLabel(
                          l10n, BusinessCount.shipments, (row['shipments'] as num).toInt()),
                    _date(l10n, row['createdAt']),
                  ].join(' · '),
                  trailing: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      BusinessTag(
                        label: row['status'] == 'suspended'
                            ? l10n.opsBusinessSuspended
                            : l10n.opsBusinessActive,
                        tone: row['status'] == 'suspended'
                            ? AppColors.danger
                            : AppColors.success,
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => _details(context, l10n, row),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: Text(l10n.opsBusinessDetails),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
