import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/repositories/business_repository.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import 'business_common.dart';
import '../shared/cancellation_summary.dart';

/// One shipment, with the responsibility it carries.
///
/// Hassan's decision of 21 Dec: a shipment belongs to the company. This sheet is
/// where that shows: who is answerable for it now, the action that moves that
/// responsibility, the delivery code inside the window where it exists, and the
/// company's own confirmation of receipt. Each of the four is refused by the server
/// for the roles that may not do it; the sheet asks first and shows the refusal.
Future<bool?> showBusinessShipment(
  BuildContext context,
  WidgetRef ref,
  String shipmentId,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Tall enough that the actions at the end of the sheet are on screen without a
    // scroll: the responsible employee, the reassignment, the code and the
    // confirmation are the point of opening it.
    builder: (BuildContext context) => ConstrainedBox(
      // The sheet is as tall as what it holds, up to most of the screen: a short
      // shipment does not open a half-empty panel, and a long one scrolls.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.80,
      ),
      child: _ShipmentSheet(shipmentId: shipmentId),
    ),
  );
}

class _ShipmentSheet extends ConsumerStatefulWidget {
  const _ShipmentSheet({required this.shipmentId});

  final String shipmentId;

  @override
  ConsumerState<_ShipmentSheet> createState() => _ShipmentSheetState();
}

class _ShipmentSheetState extends ConsumerState<_ShipmentSheet> {
  BusinessShipment? _shipment;
  List<TeamMember> _team = const <TeamMember>[];
  String? _code;
  DateTime? _codeVerifiedAt;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String? get _orgId => ref.read(workspaceControllerProvider).activeOrganizationId;

  Future<void> _load() async {
    final String? orgId = _orgId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final BusinessShipment shipment =
          await ref.read(businessRepositoryProvider).shipment(orgId, widget.shipmentId);
      List<TeamMember> team = const <TeamMember>[];
      try {
        team = (await ref.read(businessRepositoryProvider).team(orgId)).members;
      } catch (_) {
        // A dispatcher cannot read the team; the reassignment action is not theirs
        // anyway, so an empty list is the right answer rather than an error.
      }
      if (mounted) {
        setState(() {
          _shipment = shipment;
          _team = team;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCode(AppLocalizations l10n) async {
    final String? orgId = _orgId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final DeliveryCodeResult result =
          await ref.read(businessRepositoryProvider).deliveryCode(orgId, widget.shipmentId);
      if (mounted) {
        setState(() {
          _code = result.code;
          _codeVerifiedAt = result.verifiedAt;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// True while the delivery code is still a thing someone could use: the van
  /// is at the door, or the delivery is recorded and the recipient has not
  /// verified it yet.
  bool get _codeUsable {
    final BusinessShipment? shipment = _shipment;
    if (shipment == null) return false;
    if (shipment.recipientVerifiedAt != null || _codeVerifiedAt != null) return false;
    if (shipment.confirmedAt != null) return false;
    return shipment.status == 'at_dropoff' || shipment.status == 'delivered';
  }

  Future<void> _reassign(AppLocalizations l10n) async {
    final String? orgId = _orgId;
    if (orgId == null) return;
    // One sheet, two steps. The picker and the confirmation used to be a sheet
    // and a dialog on top of it, which is two scrims for one decision (Hassan,
    // section 14): the sheet asks, then asks once more in the same surface.
    final TeamMember? pick = await showModalBottomSheet<TeamMember>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) => _ReassignSheet(
        l10n: l10n,
        members: _team
            .where((TeamMember m) => m.status == 'active' && m.role != 'accountant')
            .toList(growable: false),
      ),
    );
    if (pick == null) return;
    setState(() => _busy = true);
    try {
      final BusinessShipment updated =
          // The server identifies a person by their user id, not by the membership
          // row's own id: sending the membership id would name nobody.
          await ref
              .read(businessRepositoryProvider)
              .reassign(orgId, widget.shipmentId, pick.userId);
      if (mounted) {
        setState(() => _shipment = updated);
        // The change is stated, not left to be inferred from the sheet.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.bizShipmentReassigned(pick.name))),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Filing the company's complaint against this move. The reason is required:
  /// a complaint nobody can read is a ticket with no subject.
  Future<void> _reportIssue(AppLocalizations l10n, {bool appeal = false}) async {
    final String orgId = orgIdOrThrow();
    final bool ar = Localizations.localeOf(context).languageCode == 'ar';
    final String action = appeal ? (ar ? 'اعترض على القرار' : 'Appeal decision') : l10n.bizShipmentReportIssue;
    final TextEditingController reason = TextEditingController();
    final bool? send = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(action),
        content: TextField(
          controller: reason,
          maxLines: 3,
          decoration: InputDecoration(labelText: l10n.bizShipmentIssueReason),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (send != true || !mounted || orgId != _orgId) return;
    if (reason.text.trim().length < (appeal ? 10 : 3)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'وضّح السبب بتفاصيل أكتر' : 'Please give more details')));
      return;
    }
    setState(() => _busy = true);
    try {
      final BusinessRepository repo = ref.read(businessRepositoryProvider);
      if (appeal) {
        await repo.appealShipment(orgId, widget.shipmentId, reason.text.trim());
      } else {
        await repo.fileComplaint(widget.shipmentId, orgId: orgId, reason: reason.text.trim());
      }
      final BusinessShipment fresh =
          await ref.read(businessRepositoryProvider).shipment(orgIdOrThrow(), widget.shipmentId);
      if (!mounted) return;
      setState(() => _shipment = fresh);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.bizShipmentIssueSent)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.bizShipmentIssueLate)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String orgIdOrThrow() => _orgId ?? '';

  Future<void> _confirm() async {
    final String? orgId = _orgId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final BusinessShipment updated =
          await ref.read(businessRepositoryProvider).confirmReceipt(orgId, widget.shipmentId);
      if (mounted) setState(() => _shipment = updated);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(AppLocalizations l10n) async {
    final BusinessShipment? shipment = _shipment;
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (shipment == null || orgId == null) return;
    final Map<String, Object?> preview;
    try {
      preview = await ref.read(businessRepositoryProvider).cancellationPreview(orgId, shipment.id);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(previewError(error, Localizations.localeOf(context).languageCode == 'ar'))));
      return;
    }
    if (!mounted || orgId != _orgId) return;
    final TextEditingController reason = TextEditingController();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizShipmentsCancel),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(cancellationSummary(preview, Localizations.localeOf(context).languageCode == 'ar')),
          TextField(controller: reason, maxLength: 300,
            decoration: InputDecoration(labelText: l10n.bizShipmentsCancelReason)),
        ]),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.bizShipmentsCancel),
          ),
        ],
      ),
    );
    if (!mounted || orgId != _orgId || confirmed != true || reason.text.trim().length < 3) return;
    setState(() => _busy = true);
    try {
      await ref.read(businessRepositoryProvider).cancelQuoted(orgId, shipment.id, reason.text.trim(), preview['revision']! as String);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final BusinessWorkspace? workspace = ref.watch(workspaceControllerProvider).active;
    final BusinessShipment? shipment = _shipment;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: shipment == null
            ? SizedBox(
                height: 220,
                child: Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Text(l10n.bizLoadFailedBody),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // The shipment's identity stays put while the sheet scrolls: the
                  // reference and the company's order number are what a person checks
                  // against the paper in their hand.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            shipment.reference,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        BusinessStatusChip(status: shipment.status),
                      ],
                    ),
                  ),
                  if (shipment.orderRef?.isNotEmpty == true)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.screen, 2, AppSpacing.screen, 0),
                      child: Text(
                        '${l10n.bizShipmentOrderRef}: ${shipment.orderRef}',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: AppSpacing.screen),
                      children: <Widget>[                  BusinessListCard(
                    children: <Widget>[
                      BusinessRow(
                        icon: Icons.person_outline,
                        title: shipment.receiverName,
                        subtitle: businessDateTime(l10n, shipment.scheduledAt),
                        detail: <String>[
                          if (shipment.branchName != null) shipment.branchName!,
                          if (shipment.dropoffArea != null) shipment.dropoffArea!,
                        ].join(' · '),
                        trailing: BusinessMoney(
                          amount: shipment.cost,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      BusinessRow(
                        icon: Icons.badge_outlined,
                        title: l10n.bizShipmentResponsible,
                        subtitle: shipment.assignedEmployeeName ?? l10n.bizShipmentNoResponsible,
                        trailing: shipment.reassignmentRequired
                            ? BusinessTag(
                                label: l10n.bizShipmentNeedsReassign,
                                tone: AppColors.danger,
                              )
                            : null,
                      ),
                      if ((shipment.pickupArea ?? shipment.dropoffArea) != null)
                        BusinessRow(
                          icon: Icons.route_outlined,
                          title: l10n.bizShipmentRoute,
                          subtitle: <String>[
                            if (shipment.pickupArea != null)
                              '${l10n.bizShipmentFrom} ${shipment.pickupArea}',
                            if (shipment.dropoffArea != null)
                              '${l10n.bizShipmentTo} ${shipment.dropoffArea}',
                          ].join(' · '),
                          detail: shipment.driverName ?? l10n.bizShipmentNoDriver,
                        ),
                      BusinessRow(
                        icon: Icons.payments_outlined,
                        title: l10n.bizShipmentPayment,
                        subtitle: shipment.paymentResponsibility == 'company'
                            ? l10n.bizShipmentPaymentCompany
                            : l10n.bizShipmentPaymentRecipient,
                        detail: shipment.createdByName == null
                            ? null
                            : '${l10n.bizShipmentsBy} ${shipment.createdByName}',
                      ),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: Text(
                        _describe(l10n, _error!),
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                      ),
                    ),
                  // A code that has been used, or whose move is finished, is
                  // not shown again: it is a door secret, and its work is done
                  // (Hassan, section 18).
                  if (_code != null && _codeUsable)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      // The code is the headline of this card, not a row with an icon
                      // in a square: a square glyph at the edge reads as a control,
                      // and there is nothing to tap here.
                      child: BusinessListCard(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  l10n.bizShipmentCode,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.inkMuted),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _code!,
                                  textDirection: TextDirection.ltr,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 6,
                                    color: AppColors.deepGreen,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.bizShipmentCodeHint,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  // A verified code is stated once, inside the delivery panel
                  // below, with the time it was verified: two cards saying the
                  // same thing is one too many.
                  if (_code == null &&
                      (shipment.recipientVerifiedAt != null || _codeVerifiedAt != null) &&
                      shipment.status != 'delivered' &&
                      shipment.status != 'completed')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: BusinessListCard(
                        children: <Widget>[
                          BusinessRow(
                            icon: Icons.verified_outlined,
                            title: l10n.bizShipmentCodeVerified,
                            subtitle: businessDateTime(
                                l10n, shipment.recipientVerifiedAt ?? _codeVerifiedAt!),
                            tone: AppColors.success,
                          ),
                        ],
                      ),
                    ),
                  // Before the company confirms receipt, the facts it is
                  // confirming: when it arrived, who took it, whether the
                  // recipient verified, and whether anything is open against it.
                  if (shipment.status == 'delivered' || shipment.status == 'completed')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: BusinessListCard(
                        children: <Widget>[
                          BusinessRow(
                            icon: Icons.schedule_rounded,
                            title: l10n.bizShipmentDeliveredAt,
                            subtitle: shipment.deliveredAt == null
                                ? businessDateTime(l10n, shipment.scheduledAt)
                                : businessDateTime(l10n, shipment.deliveredAt!),
                          ),
                          BusinessRow(
                            icon: Icons.person_pin_circle_outlined,
                            title: l10n.bizNewDelivery,
                            subtitle: <String>[
                              shipment.receiverName,
                              if (shipment.receiverPhone != null)
                                businessPhone(shipment.receiverPhone!),
                            ].join(' · '),
                          ),
                          BusinessRow(
                            icon: Icons.verified_outlined,
                            tone: shipment.recipientVerifiedAt != null
                                ? AppColors.success
                                : AppColors.warning,
                            title: l10n.bizShipmentVerification,
                            subtitle: shipment.recipientVerifiedAt != null
                                ? '${l10n.bizShipmentVerifyDone} · '
                                    '${businessDateTime(l10n, shipment.recipientVerifiedAt!)}'
                                : l10n.bizShipmentVerifyPending,
                          ),
                          if (shipment.hasComplaint)
                            BusinessRow(
                              icon: Icons.report_gmailerrorred_rounded,
                              tone: AppColors.danger,
                              title: l10n.bizShipmentIssueOpen,
                            ),
                        ],
                      ),
                    ),
                  // A cancelled move says why, in the company's own words. The
                  // reason is the company's note: it is never shown to a driver
                  // or a recipient.
                  if (shipment.status == 'cancelled' && shipment.cancelReason?.isNotEmpty == true)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: BusinessListCard(
                        children: <Widget>[
                          BusinessRow(
                            icon: Icons.cancel_outlined,
                            title: l10n.bizShipmentCancelReasonLabel,
                            subtitle: shipment.cancelReason,
                            tone: AppColors.danger,
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if ((shipment.isActive || shipment.status == 'delivered') && (workspace?.can('shipments.reassign') ?? false))
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => _reassign(l10n),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.divider),
                              foregroundColor: AppColors.deepGreen,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                            label: Text(l10n.bizShipmentReassign),
                          ),
                        const SizedBox(height: AppSpacing.xs),
                        // The destructive action lives here, one deliberate tap
                        // inside the shipment, and not on the scrolling list where
                        // a thumb could land on it. Only a role the server grants
                        // cancellation to sees it, and only while the move is live.
                        if (shipment.isActive && (workspace?.can('shipments.cancel') ?? false))
                          TextButton(
                            onPressed: _busy ? null : () => _cancel(l10n),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              minimumSize: const Size.fromHeight(44),
                            ),
                            child: Text(l10n.bizShipmentsCancel),
                          ),
                        const SizedBox(height: AppSpacing.xs),
                        if ((shipment.status == 'at_dropoff' || shipment.status == 'delivered') &&
                            _code == null &&
                            shipment.recipientVerifiedAt == null &&
                            _codeVerifiedAt == null)
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => _showCode(l10n),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.divider),
                              foregroundColor: AppColors.deepGreen,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(Icons.visibility_outlined, size: 20),
                            label: Text(l10n.bizShipmentCodeShow),
                          ),
                        if (shipment.status == 'delivered' && shipment.confirmedAt == null) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: _busy ? null : _confirm,
                              // The last commitment is dark green with white
                              // text, the same as the personal booking's
                              // confirmation: lime is for the action that moves
                              // you forward, not for the one that closes
                              // (Hassan, sections 3 and 14).
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.deepGreen,
                                foregroundColor: AppColors.onDark,
                                elevation: 0,
                              ),
                              child: Text(l10n.bizShipmentConfirm),
                            ),
                          ),
                        ],
                        // The other thing a company does with a delivery it is
                        // not happy about. Offered only where the server opens a
                        // complaint, and only to a role that may file one.
                        if (shipment.appealEligible && (workspace?.can('complaints.create') ?? false) &&
                            (workspace?.can('shipments.costs') ?? false))
                          TextButton(
                            onPressed: _busy ? null : () => _reportIssue(l10n, appeal: true),
                            child: Text(Localizations.localeOf(context).languageCode == 'ar' ? 'اعترض على القرار' : 'Appeal decision'),
                          ),
                        if (!shipment.hasComplaint && !shipment.appealEligible && (workspace?.can('complaints.create') ?? false) &&
                            (shipment.status == 'delivered' || shipment.status == 'completed'))
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: TextButton.icon(
                              onPressed: _busy || shipment.hasComplaint
                                  ? null
                                  : () => _reportIssue(l10n),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger,
                                minimumSize: const Size.fromHeight(44),
                              ),
                              icon: const Icon(Icons.report_gmailerrorred_rounded, size: 18),
                              label: Text(l10n.bizShipmentReportIssue),
                            ),
                          ),
                        if (shipment.confirmedAt != null)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Text(
                              l10n.bizShipmentConfirmedBy(shipment.confirmedByName ?? '—'),
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.inkMuted),
                            ),
                          ),
                      ],
                    ),
                  ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// A refusal from the server says why in a code; this turns it into a sentence.
  String _describe(AppLocalizations l10n, Object error) {
    final String text = error.toString();
    if (text.contains('code_not_due')) return l10n.bizShipmentCodeHint;
    if (text.contains('not_assigned')) return l10n.bizShipmentNeedsReassign;
    if (text.contains('role_forbidden')) return l10n.bizNoPermission;
    if (text.contains('receipt_needs_')) return l10n.bizShipmentCodeHint;
    return l10n.bizLoadFailedBody;
  }
}

/// The reassignment, in one surface: the list of people who can be responsible
/// for a shipment, then the one question that makes it deliberate.
///
/// The picker used to be a sheet and the confirmation a dialog over it. Two
/// scrims for one decision, and the person underneath stayed dimmed for the
/// whole exchange (Hassan, section 14).
class _ReassignSheet extends StatefulWidget {
  const _ReassignSheet({required this.l10n, required this.members});

  final AppLocalizations l10n;
  final List<TeamMember> members;

  @override
  State<_ReassignSheet> createState() => _ReassignSheetState();
}

class _ReassignSheetState extends State<_ReassignSheet> {
  TeamMember? _picked;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    final ThemeData theme = Theme.of(context);
    final TeamMember? picked = _picked;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (picked == null) ...<Widget>[
              Text(l10n.bizShipmentReassignPick,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.xs),
              for (final TeamMember member in widget.members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline),
                  title: Text(member.name),
                  subtitle: Text(businessRoleLabel(l10n, member.role)),
                  onTap: () => setState(() => _picked = member),
                ),
            ] else ...<Widget>[
              Text(l10n.bizShipmentReassign,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.xxs),
              Text(l10n.bizShipmentReassignConfirm(picked.name),
                  style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted)),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(picked),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepGreen,
                  minimumSize: const Size.fromHeight(AppSpacing.touchMin),
                ),
                child: Text(l10n.bizShipmentReassign),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton(
                onPressed: () => setState(() => _picked = null),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.outline),
                  foregroundColor: AppColors.deepGreen,
                  minimumSize: const Size.fromHeight(AppSpacing.touchMin),
                ),
                child: Text(l10n.bizCancel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
