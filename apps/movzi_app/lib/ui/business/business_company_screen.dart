import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_page_header.dart';
import 'business_common.dart';
import 'business_switcher.dart';

/// The company's own screen (section 18): who it is, what it has, and the doors
/// to everything it manages.
///
/// Every row is gated by the role the server reported. A dispatcher sees the
/// branches and the customers because a dispatcher uses them; the team row is
/// absent rather than disabled, and the server would refuse the call anyway.
class BusinessCompanyScreen extends ConsumerStatefulWidget {
  const BusinessCompanyScreen({
    required this.onOpenBranches,
    required this.onOpenCustomers,
    required this.onOpenTemplates,
    required this.onOpenTeam,
    required this.onOpenReports,
    super.key,
  });

  final VoidCallback onOpenBranches;
  final VoidCallback onOpenCustomers;
  final VoidCallback onOpenTemplates;
  final VoidCallback onOpenTeam;
  final VoidCallback onOpenReports;

  @override
  ConsumerState<BusinessCompanyScreen> createState() => _BusinessCompanyScreenState();
}

class _BusinessCompanyScreenState extends ConsumerState<BusinessCompanyScreen> {
  BusinessWorkspace? _org;
  TeamView? _team;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    try {
      final BusinessWorkspace organization = await ref.read(businessRepositoryProvider).organization(orgId);
      TeamView? team;
      try {
        team = await ref.read(businessRepositoryProvider).team(orgId);
      } catch (_) {
        team = null;
      }
      if (mounted) {
        setState(() {
          _org = organization;
          _team = team;
        });
      }
    } catch (_) {
      // The switcher's copy of the workspace is already on screen; a failed
      // refresh leaves that in place rather than blanking the page.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    final BusinessWorkspace? active = workspace.active ?? _org;
    if (active == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: <Widget>[
        MovziPageHeader(title: l10n.bizCompanyTitle),
        BusinessHeaderCard(
          workspace: active,
          onSwitch: () => showBusinessSwitcher(context, ref),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
          child: Row(
            children: <Widget>[
              Icon(Icons.groups_outlined, size: 18, color: AppColors.inkMuted),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                _team == null
                    ? '—'
                    : businessCountLabel(l10n, BusinessCount.members, _team!.members.length),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Row(
            children: <Widget>[
              const Icon(Icons.verified_outlined, size: 18, color: AppColors.inkMuted),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '${l10n.bizCompanyVerification}: '
                '${active.verificationStatus == 'verified' ? l10n.bizCompanyVerified : l10n.bizCompanyBasic}',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
        _section(context, l10n.bizCompanyManage, <_CompanyRow>[
          _CompanyRow(Icons.storefront_outlined, l10n.bizNavBranches, widget.onOpenBranches),
          _CompanyRow(Icons.people_outline, l10n.bizNavCustomers, widget.onOpenCustomers),
          _CompanyRow(Icons.inventory_2_outlined, l10n.bizNavTemplates, widget.onOpenTemplates),
          if (active.can('team.manage'))
            _CompanyRow(Icons.badge_outlined, l10n.bizNavTeam, widget.onOpenTeam),
        ]),
        // Reports are the only financial surface this product has. "Transport
        // expenses" and "receipts" used to sit here pointing at the team screen,
        // which is a button that lies about where it goes; they are gone until
        // there is a screen behind them.
        if (active.can('reports.view'))
          _section(context, l10n.bizCompanyFinance, <_CompanyRow>[
            _CompanyRow(Icons.table_chart_outlined, l10n.bizReportsTitle, widget.onOpenReports),
          ]),
        _section(context, l10n.bizCompanySettings, <_CompanyRow>[
          _CompanyRow(Icons.swap_horiz_rounded, l10n.bizWorkspaceTitle,
              () => showBusinessSwitcher(context, ref)),
          _CompanyRow(
            Icons.language_rounded,
            l10n.bizCompanyLanguage,
            () => ref.read(localeProvider.notifier).setLanguage(
                  Localizations.localeOf(context).languageCode == 'ar' ? 'en' : 'ar',
                ),
          ),
        ]),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<_CompanyRow> rows) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screen, AppSpacing.md, AppSpacing.screen, AppSpacing.xs),
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        BusinessListCard(
          children: <Widget>[
            for (final _CompanyRow row in rows)
              BusinessRow(
                icon: row.icon,
                title: row.label,
                // A row that opens a screen points the way. The three dots
                // promised a menu that did not exist.
                trailing: Icon(
                  Localizations.localeOf(context).languageCode == 'ar'
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 22,
                  color: AppColors.inkMuted,
                ),
                onTap: row.onTap,
              ),
          ],
        ),
      ],
    );
  }
}

/// One door on the company screen.
class _CompanyRow {
  const _CompanyRow(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}
