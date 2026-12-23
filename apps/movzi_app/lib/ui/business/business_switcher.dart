import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import 'business_common.dart';
import 'business_onboarding_screen.dart';

/// The workspace switcher (section 17).
///
/// The personal account is always a row, because a person is still a customer
/// after they start a company. Each company row carries the role this person
/// holds in it, which is what makes "مالك" and "مدير" different doors into the
/// same app rather than two accounts.
Future<void> showBusinessSwitcher(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (BuildContext context) => const _WorkspaceSheet(),
  );
}

class _WorkspaceSheet extends ConsumerStatefulWidget {
  const _WorkspaceSheet();

  @override
  ConsumerState<_WorkspaceSheet> createState() => _WorkspaceSheetState();
}

class _WorkspaceSheetState extends ConsumerState<_WorkspaceSheet> {
  bool _busy = false;

  Future<void> _select(String? organizationId) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(workspaceControllerProvider.notifier).select(organizationId);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${l10n.bizWorkspaceSwitchFailed} $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState state = ref.watch(workspaceControllerProvider);
    final String? activeId = state.activeOrganizationId;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
              child: Text(
                l10n.bizWorkspaceTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.greenTint,
                child: Icon(Icons.person_outline, color: AppColors.deepGreen),
              ),
              title: Text(state.personalName.isEmpty ? l10n.bizWorkspacePersonal : state.personalName),
              subtitle: Text(
                <String>[
                  l10n.bizWorkspacePersonal,
                  // The same LTR formatter every other screen uses: in an Arabic
                  // paragraph a bare "+2011…" puts the plus on the wrong side.
                  if (state.personalPhone.isNotEmpty) businessPhone(state.personalPhone),
                ].join(' · '),
              ),
              trailing: activeId == null
                  ? const Icon(Icons.check_circle, color: AppColors.deepGreen)
                  : null,
              onTap: _busy || activeId == null ? null : () => _select(null),
            ),
            for (final BusinessWorkspace workspace in state.businesses)
              ListTile(
                leading: BusinessAvatar(workspace: workspace, size: 40),
                title: Text(workspace.name),
                subtitle: Text(businessRoleLabel(l10n, workspace.role)),
                trailing: activeId == workspace.organizationId
                    ? const Icon(Icons.check_circle, color: AppColors.deepGreen)
                    : null,
                onTap: _busy || activeId == workspace.organizationId
                    ? null
                    : () => _select(workspace.organizationId),
              ),
            if (state.invitations.isNotEmpty) ...<Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xxs),
                child: Text(
                  l10n.bizInvitationsTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              for (final MyInvitation invitation in state.invitations)
                ListTile(
                  leading: const Icon(Icons.mail_outline, color: AppColors.warning),
                  title: Text(invitation.organizationName),
                  subtitle: Text(businessRoleLabel(l10n, invitation.role)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                setState(() => _busy = true);
                                try {
                                  await ref
                                      .read(workspaceControllerProvider.notifier)
                                      .acceptInvitation(invitation.id);
                                  if (context.mounted) Navigator.of(context).pop();
                                } catch (_) {
                                  if (mounted) setState(() => _busy = false);
                                }
                              },
                        child: Text(l10n.bizInvitationAccept),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => ref
                                .read(workspaceControllerProvider.notifier)
                                .rejectInvitation(invitation.id),
                        child: Text(l10n.bizInvitationReject),
                      ),
                    ],
                  ),
                ),
            ],
            const Divider(height: AppSpacing.md),
            ListTile(
              leading: const Icon(Icons.add_business_outlined, color: AppColors.deepGreen),
              title: Text(l10n.bizWorkspaceCreate),
              onTap: _busy
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const _CreateBusinessRoute(),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }
}

/// The onboarding route the switcher opens: the real three-step flow, not a
/// placeholder. Creating a company from the switcher lands in its dashboard.
class _CreateBusinessRoute extends StatelessWidget {
  const _CreateBusinessRoute();

  @override
  Widget build(BuildContext context) {
    return BusinessOnboardingScreen(
      onCreated: (BusinessWorkspace workspace) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      },
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}
