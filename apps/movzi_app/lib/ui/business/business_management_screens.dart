import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/repositories/business_repository.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import 'business_common.dart';

/// Branches, customers, templates and the team: the four lists a company keeps.
///
/// They are in one file because they are the same screen four times - a titled
/// list, one primary action, rows that open a sheet - and keeping them together
/// is what stops them drifting into four different ideas of a row.

class BusinessBranchesScreen extends ConsumerStatefulWidget {
  const BusinessBranchesScreen({this.onBookFrom, super.key});

  /// Booking straight from a branch, without walking back through the tab bar
  /// and re-choosing the branch that was just tapped.
  final void Function(OrgBranch branch)? onBookFrom;

  @override
  ConsumerState<BusinessBranchesScreen> createState() => _BusinessBranchesScreenState();
}

class _BusinessBranchesScreenState extends ConsumerState<BusinessBranchesScreen> {
  List<OrgBranch> _rows = const <OrgBranch>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final List<OrgBranch> rows = await ref
          .read(businessRepositoryProvider)
          .branches(orgId, includeArchived: true);
      if (mounted) setState(() => _rows = rows);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final WorkspaceState workspace = ref.watch(workspaceControllerProvider);
    final bool canWrite = workspace.active?.can('branches.write') ?? false;
    final List<OrgBranch> live = _rows.where((OrgBranch b) => !b.isArchived).toList();
    return Scaffold(
      // One title per page. The app bar carries the name of the screen; the body
      // used to print it again in a second, larger heading, which is the
      // duplication Hassan called out.
      appBar: AppBar(title: Text(l10n.bizNavBranches)),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // The count says what it counts: «3 فروع», never a bare 3.
                      Text(
                        businessCountLabel(l10n, BusinessCount.branches, live.length),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.bizBranchesIntro,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.inkMuted, height: 1.5),
                      ),
                    ],
                  ),
                ),
                if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: MovziEmptyState(
                      icon: Icons.storefront_outlined,
                      title: l10n.bizCountBranchesZero,
                      body: l10n.bizBranchMainHint,
                    ),
                  )
                else
                  BusinessListCard(
                    children: <Widget>[
                      for (final OrgBranch branch in _rows)
                        BusinessRow(
                          icon: branch.kind == 'warehouse'
                              ? Icons.warehouse_outlined
                              : Icons.storefront_outlined,
                          tone: branch.isArchived ? AppColors.inkMuted : AppColors.deepGreen,
                          title: branch.name,
                          subtitle: <String>[
                            branch.kind == 'warehouse'
                                ? l10n.bizBranchKindWarehouse
                                : l10n.bizBranchKindStore,
                            if (branch.area != null) branch.area!,
                            if (branch.contactName != null &&
                                branch.contactName!.isNotEmpty)
                              '${l10n.bizNewContact}: ${branch.contactName}',
                            if (branch.contactPhone != null &&
                                branch.contactPhone!.isNotEmpty)
                              businessPhone(branch.contactPhone!),
                          ].join(' · '),
                          detail: branch.fullAddress,
                          trailing: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (branch.isArchived)
                                BusinessTag(label: l10n.bizBranchArchived)
                              else if (branch.isPreferred)
                                BusinessTag(
                                  label: l10n.bizBranchMain,
                                  tone: AppColors.deepGreen,
                                ),
                              if (!branch.isArchived &&
                                  widget.onBookFrom != null) ...<Widget>[
                                const SizedBox(height: 4),
                                // The thing a branch is for, one tap from the
                                // branch: booking from it.
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onBookFrom!(branch);
                                  },
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                  ),
                                  child: Text(l10n.bizBranchBookFrom),
                                ),
                              ],
                              if (canWrite && !branch.isArchived) ...<Widget>[
                                const SizedBox(height: 4),
                                if (!branch.isPreferred)
                                  TextButton(
                                    onPressed: () async {
                                      final String? orgId = ref
                                          .read(workspaceControllerProvider)
                                          .activeOrganizationId;
                                      if (orgId == null) return;
                                      await ref
                                          .read(businessRepositoryProvider)
                                          .updateBranch(orgId, branch.id,
                                              <String, Object?>{'isPreferred': true});
                                      if (!context.mounted) return;
                                      await _load();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(l10n.bizBranchMainSet)),
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(0, 32),
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                    ),
                                    child: Text(l10n.bizBranchSetMain),
                                  ),
                                // A word, not a row of dots: the row used to end in
                                // an unlabelled glyph that read as broken text.
                                TextButton(
                                  onPressed: () => _branchActions(context, l10n, branch),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                  ),
                                  child: Text(l10n.bizBranchEdit),
                                ),
                              ],
                            ],
                          ),
                          onTap: canWrite && !branch.isArchived
                              ? () => _branchActions(context, l10n, branch)
                              : null,
                        ),
                    ],
                  ),
                if (live.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.info_outline_rounded,
                            size: 16, color: AppColors.inkMuted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.bizBranchMainHint,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.inkMuted, height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (canWrite)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () => _addBranch(context, l10n),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.deepGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                          textStyle: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(l10n.bizBranchAdd),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _branchActions(BuildContext context, AppLocalizations l10n, OrgBranch branch) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(l10n.bizBranchSetPreferred),
              onTap: () async {
                Navigator.of(context).pop();
                await ref.read(businessRepositoryProvider).preferBranch(orgId, branch.id);
                await _load();
              },
            ),
            if (_rows.where((OrgBranch row) => !row.isArchived).length > 1)
            ListTile(
              leading: const Icon(Icons.archive_outlined, color: AppColors.danger),
              title: Text(l10n.bizBranchArchive,
                  style: const TextStyle(color: AppColors.danger)),
              onTap: () async {
                Navigator.of(context).pop();
                await ref.read(businessRepositoryProvider).archiveBranch(orgId, branch.id);
                await _load();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addBranch(BuildContext context, AppLocalizations l10n) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    final TextEditingController name = TextEditingController();
    final TextEditingController area = TextEditingController();
    final TextEditingController address = TextEditingController();
    String kind = 'branch';
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizBranchAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: l10n.bizOnboardingBusinessName),
            ),
            TextField(
              controller: area,
              decoration: InputDecoration(labelText: l10n.bizOnboardingArea),
            ),
            TextField(
              controller: address,
              decoration: InputDecoration(labelText: l10n.bizOnboardingAddress),
            ),
            DropdownButtonFormField<String>(
              initialValue: kind,
              items: <DropdownMenuItem<String>>[
                for (final String value in <String>[
                  'branch',
                  'showroom',
                  'warehouse',
                  'factory',
                  'office',
                  'other',
                ])
                  DropdownMenuItem<String>(value: value, child: Text(value)),
              ],
              onChanged: (String? value) => kind = value ?? 'branch',
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.bizSave),
          ),
        ],
      ),
    );
    if (saved != true) return;
    await ref.read(businessRepositoryProvider).addBranch(orgId, <String, Object?>{
      'name': name.text.trim(),
      'kind': kind,
      'area': area.text.trim(),
      'address': address.text.trim(),
      'governorate': 'القاهرة',
    });
    await _load();
  }
}

class BusinessCustomersScreen extends ConsumerStatefulWidget {
  const BusinessCustomersScreen({this.onBookFor, super.key});

  /// A shipment for this customer, opened already knowing who they are.
  final void Function(BusinessCustomer customer)? onBookFor;

  @override
  ConsumerState<BusinessCustomersScreen> createState() => _BusinessCustomersScreenState();
}

class _BusinessCustomersScreenState extends ConsumerState<BusinessCustomersScreen> {
  List<BusinessCustomer> _rows = const <BusinessCustomer>[];
  bool _busy = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({String search = ''}) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final List<BusinessCustomer> rows =
          await ref.read(businessRepositoryProvider).customers(orgId, search: search);
      if (mounted) setState(() => _rows = rows);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A new customer is a name, a phone and the address its shipments go to.
  Future<void> _addCustomer(BuildContext context, AppLocalizations l10n) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    final TextEditingController name = TextEditingController();
    final TextEditingController phone = TextEditingController();
    final TextEditingController area = TextEditingController();
    final TextEditingController address = TextEditingController();
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizCustomerAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: l10n.bizNewReceiverName),
            ),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l10n.bizNewReceiverPhone),
            ),
            TextField(
              controller: area,
              decoration: InputDecoration(labelText: l10n.bizOnboardingArea),
            ),
            TextField(
              controller: address,
              decoration: InputDecoration(labelText: l10n.bizOnboardingAddress),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.bizSave),
          ),
        ],
      ),
    );
    if (save != true || name.text.trim().isEmpty || phone.text.trim().isEmpty) return;
    await ref.read(businessRepositoryProvider).addCustomer(orgId, <String, Object?>{
      'name': name.text.trim(),
      'phone': phone.text.trim(),
      if (address.text.trim().isNotEmpty)
        'address': <String, Object?>{
          'label': area.text.trim().isEmpty ? l10n.bizNewAddress : area.text.trim(),
          'area': area.text.trim(),
          'address': address.text.trim(),
        },
    });
    await _load(search: _search);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool canWrite =
        ref.watch(workspaceControllerProvider).active?.can('customers.write') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bizNavCustomers)),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        businessCountLabel(l10n, BusinessCount.customers, _rows.length),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.bizCustomersIntro,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.inkMuted, height: 1.5),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  child: TextField(
                    // A directory without a search is a list you scroll. The server
                    // already filters by name or phone; this is the way in.
                    onChanged: (String value) {
                      _search = value.trim();
                      _load(search: _search);
                    },
                    decoration: InputDecoration(
                      hintText: l10n.bizCustomerSearch,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: MovziEmptyState(
                      icon: Icons.people_outline,
                      title: l10n.bizCustomerEmpty,
                      body: l10n.bizCustomersIntro,
                    ),
                  )
                else
                  BusinessListCard(
                    children: <Widget>[
                      for (final BusinessCustomer customer in _rows)
                        BusinessRow(
                          icon: Icons.person_outline,
                          title: customer.name,
                          // The number reads left to right inside an Arabic line.
                          subtitle: businessPhone(customer.phone),
                          detail: customer.defaultAddress == null
                              ? null
                              : <String>[
                                  customer.defaultAddress!.area,
                                  customer.defaultAddress!.address,
                                ].where((String part) => part.isNotEmpty).join(' · '),
                          trailing: widget.onBookFor == null
                              ? null
                              : TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onBookFor!(customer);
                                  },
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                  ),
                                  child: Text(l10n.bizCustomerBook),
                                ),
                        ),
                    ],
                  ),
                if (canWrite)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () => _addCustomer(context, l10n),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.deepGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                        label: Text(l10n.bizCustomerAdd),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class BusinessTemplatesScreen extends ConsumerStatefulWidget {
  const BusinessTemplatesScreen({this.onUse, super.key});

  /// Booking from this template: the cargo is already described.
  final void Function(ShipmentTemplate template)? onUse;

  @override
  ConsumerState<BusinessTemplatesScreen> createState() => _BusinessTemplatesScreenState();
}

class _BusinessTemplatesScreenState extends ConsumerState<BusinessTemplatesScreen> {
  List<ShipmentTemplate> _rows = const <ShipmentTemplate>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final List<ShipmentTemplate> rows =
          await ref.read(businessRepositoryProvider).templates(orgId);
      if (mounted) setState(() => _rows = rows);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A new template is a name and the cargo list it stands for. The price is
  /// never stored: a template is repriced at booking time.
  Future<void> _addTemplate(BuildContext context, AppLocalizations l10n) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    final TextEditingController name = TextEditingController();
    final TextEditingController pieces = TextEditingController(text: '1');
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizTemplateAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: l10n.bizOnboardingBusinessName),
            ),
            TextField(
              controller: pieces,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.bizNewPiecesLabel),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.bizSave),
          ),
        ],
      ),
    );
    if (save != true || name.text.trim().isEmpty) return;
    final int count = int.tryParse(pieces.text.trim()) ?? 1;
    await ref.read(businessRepositoryProvider).addTemplate(orgId, <String, Object?>{
      'name': name.text.trim(),
      'items': <Object?>[
        <String, Object?>{'category': 'boxes', 'quantity': count < 1 ? 1 : count},
      ],
      'loadingHelp': false,
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool canWrite =
        ref.watch(workspaceControllerProvider).active?.can('templates.write') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bizNavTemplates)),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        businessCountLabel(l10n, BusinessCount.templates, _rows.length),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.bizTemplatesIntro,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.inkMuted, height: 1.5),
                      ),
                    ],
                  ),
                ),
                if (_rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: MovziEmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: l10n.bizTemplateEmpty,
                      body: l10n.bizTemplatesIntro,
                    ),
                  )
                else
                  BusinessListCard(
                    children: <Widget>[
                      for (final ShipmentTemplate template in _rows)
                        BusinessRow(
                          icon: Icons.inventory_2_outlined,
                          title: template.name,
                          subtitle: <String>[
                            businessCountLabel(
                                l10n, BusinessCount.pieces, template.pieces),
                            if (template.handlingNotes?.isNotEmpty == true)
                              template.handlingNotes!,
                          ].join(' · '),
                          // The template exists to be used. Archiving was the only
                          // thing on the row, which made the destructive action the
                          // visible one.
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (widget.onUse != null)
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onUse!(template);
                                  },
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                  ),
                                  child: Text(l10n.bizTemplateUse),
                                ),
                              PopupMenuButton<String>(
                                tooltip: l10n.bizTemplateActions,
                                onSelected: (String action) async {
                                  final String? orgId = ref
                                      .read(workspaceControllerProvider)
                                      .activeOrganizationId;
                                  if (orgId == null) return;
                                  final BusinessRepository repository =
                                      ref.read(businessRepositoryProvider);
                                  if (action == 'copy') {
                                    await repository.duplicateTemplate(orgId, template.id);
                                  } else if (action == 'archive') {
                                    await repository.archiveTemplate(orgId, template.id);
                                  }
                                  await _load();
                                },
                                itemBuilder: (BuildContext context) =>
                                    <PopupMenuEntry<String>>[
                                  PopupMenuItem<String>(
                                      value: 'copy', child: Text(l10n.bizTemplateCopy)),
                                  PopupMenuItem<String>(
                                    value: 'archive',
                                    child: Text(
                                      l10n.bizBranchArchive,
                                      style: const TextStyle(color: AppColors.danger),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                if (canWrite)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () => _addTemplate(context, l10n),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.deepGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(l10n.bizTemplateAdd),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class BusinessTeamScreen extends ConsumerStatefulWidget {
  const BusinessTeamScreen({super.key});

  @override
  ConsumerState<BusinessTeamScreen> createState() => _BusinessTeamScreenState();
}

class _BusinessTeamScreenState extends ConsumerState<BusinessTeamScreen> {
  TeamView? _team;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final TeamView team = await ref.read(businessRepositoryProvider).team(orgId);
      if (mounted) setState(() => _team = team);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Taking someone out of the company. The server refuses while they are still
  /// responsible for live shipments, and the screen says why in the same words
  /// instead of showing a raw error: the way out is to move the responsibility
  /// first, which is exactly what the refusal is about.
  Future<void> _remove(
    BuildContext context,
    AppLocalizations l10n,
    String orgId,
    TeamMember member,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizTeamRemove),
        content: Text(l10n.bizTeamRemoveConfirm(member.name)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: Text(l10n.bizTeamRemove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(businessRepositoryProvider).removeMember(orgId, member.id);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.bizTeamRemoveBlocked)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TeamView? team = _team;
    final List<TeamMember> members = team?.members ?? const <TeamMember>[];
    final List<PendingInvitation> pending = team?.invitations ?? const <PendingInvitation>[];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bizNavTeam)),
      body: _busy || team == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        businessCountLabel(l10n, BusinessCount.members, members.length),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.bizTeamIntro,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.inkMuted, height: 1.5),
                      ),
                    ],
                  ),
                ),
                BusinessListCard(
                  children: <Widget>[
                    for (final TeamMember member in members)
                      BusinessRow(
                        icon: Icons.person_outline,
                        tone: member.role == 'owner' ? AppColors.deepGreen : AppColors.greenMid,
                        title: member.name,
                        subtitle: <String>[
                          businessRoleLabel(l10n, member.role),
                          if (member.status != 'active')
                            businessMemberStatusLabel(l10n, member.status),
                        ].join(' · '),
                        detail: businessPhone(member.phone),
                        trailing: member.isYou
                            ? BusinessTag(label: l10n.bizYou)
                            : (team.canManage
                                ? PopupMenuButton<String>(
                                    tooltip: l10n.bizTeamChangeRole,
                                    onSelected: (String action) async {
                                      final String? orgId = ref
                                          .read(workspaceControllerProvider)
                                          .activeOrganizationId;
                                      if (orgId == null) return;
                                      if (action.startsWith('role:')) {
                                        await ref
                                            .read(businessRepositoryProvider)
                                            .changeRole(
                                                orgId, member.id, action.substring(5));
                                        await _load();
                                        return;
                                      }
                                      await _remove(context, l10n, orgId, member);
                                    },
                                    itemBuilder: (BuildContext context) =>
                                        <PopupMenuEntry<String>>[
                                      for (final String role in <String>[
                                        'manager',
                                        'dispatcher',
                                        'accountant',
                                      ])
                                        PopupMenuItem<String>(
                                          value: 'role:$role',
                                          child: Text(businessRoleLabel(l10n, role)),
                                        ),
                                      const PopupMenuDivider(),
                                      PopupMenuItem<String>(
                                        value: 'remove',
                                        child: Text(
                                          l10n.bizTeamRemove,
                                          style: const TextStyle(color: AppColors.danger),
                                        ),
                                      ),
                                    ],
                                  )
                                : null),
                      ),
                  ],
                ),
                if (pending.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
                    child: Text(
                      l10n.bizInvitationsTitle,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  BusinessListCard(
                    children: <Widget>[
                      for (final PendingInvitation invitation in pending)
                        BusinessRow(
                          icon: Icons.mail_outline,
                          tone: AppColors.warning,
                          title: businessPhone(invitation.phone),
                          subtitle: businessRoleLabel(l10n, invitation.role),
                          trailing: team.canManage
                              ? IconButton(
                                  tooltip: l10n.bizInvitationRevoke,
                                  icon: const Icon(Icons.close_rounded, size: 20),
                                  onPressed: () async {
                                    final String? orgId = ref
                                        .read(workspaceControllerProvider)
                                        .activeOrganizationId;
                                    if (orgId == null) return;
                                    await ref
                                        .read(businessRepositoryProvider)
                                        .revokeInvitation(orgId, invitation.id);
                                    await _load();
                                  },
                                )
                              : null,
                        ),
                    ],
                  ),
                ],
                if (team.canManage)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () => _invite(context, l10n),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.deepGreen,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                        label: Text(l10n.bizTeamInvite),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _invite(BuildContext context, AppLocalizations l10n) async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    final TextEditingController phone = TextEditingController();
    String role = 'dispatcher';
    final bool? send = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bizTeamInvite),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l10n.bizOnboardingPhone),
            ),
            DropdownButtonFormField<String>(
              initialValue: role,
              items: <DropdownMenuItem<String>>[
                for (final String value in <String>['manager', 'dispatcher', 'accountant'])
                  DropdownMenuItem<String>(
                    value: value,
                    child: Text(businessRoleLabel(l10n, value)),
                  ),
              ],
              onChanged: (String? value) => role = value ?? 'dispatcher',
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.bizCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.bizTeamInvite),
          ),
        ],
      ),
    );
    if (send != true || phone.text.trim().length < 8) return;
    try {
      await ref.read(businessRepositoryProvider).invite(orgId, phone.text.trim(), role);
      await _load();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }
}
