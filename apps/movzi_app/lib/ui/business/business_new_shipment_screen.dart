import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/models/quote.dart';
import '../../data/models/requests.dart';
import '../../data/models/zone.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../core/formatting/cairo_date.dart';
import '../../l10n/app_localizations.dart';
import '../shared/money_text.dart';
import '../shared/movzi_empty_state.dart';
import 'business_common.dart';

/// Booking a move for the company (section 9).
///
/// Three screens, not five: a returning dispatcher already knows the branch, the
/// customer and the cargo, so the form opens on what changes (who receives it)
/// and ends on a price the server produced. The price comes from the same quote
/// endpoint the customer app uses; this screen never computes money.
class BusinessNewShipmentScreen extends ConsumerStatefulWidget {
  const BusinessNewShipmentScreen({
    required this.onBooked,
    this.initialBranchId,
    this.initialTemplateId,
    this.initialCustomerId,
    super.key,
  });

  /// What the person tapped to get here: a branch, a template, a customer. The
  /// screen opens on that choice instead of asking for it again.
  final String? initialBranchId;
  final String? initialTemplateId;
  final String? initialCustomerId;

  /// Called after the server accepted the booking, so the shell can move the
  /// person to the shipment list they just added to.
  final void Function(BusinessShipment shipment) onBooked;

  @override
  ConsumerState<BusinessNewShipmentScreen> createState() => _BusinessNewShipmentScreenState();
}

class _BusinessNewShipmentScreenState extends ConsumerState<BusinessNewShipmentScreen> {
  int _step = 0;
  bool _busy = false;
  Object? _error;

  List<OrgBranch> _branches = const <OrgBranch>[];
  List<BusinessCustomer> _customers = const <BusinessCustomer>[];
  List<ShipmentTemplate> _templates = const <ShipmentTemplate>[];
  List<Zone> _zones = const <Zone>[];

  String? _branchId;
  BusinessCustomer? _customer;
  String? _templateId;
  Zone? _pickupZone;
  Zone? _dropoffZone;
  final TextEditingController _receiverName = TextEditingController();
  final TextEditingController _receiverPhone = TextEditingController();
  final TextEditingController _dropoffAddress = TextEditingController();
  final TextEditingController _orderRef = TextEditingController();
  final TextEditingController _driverNote = TextEditingController();
  final TextEditingController _internalNote = TextEditingController();
  bool _loadingHelp = false;
  bool _saveCustomer = false;
  String _payment = 'company';

  Quote? _quote;
  Map<String, int> _pieces = <String, int>{'boxes': 4};

  /// When the company wants the load picked up. The quote is priced against this
  /// moment, so changing it re-prices rather than reusing an old number.
  /// Cairo wall-clock, from the one clock the app reads, so the default slot is
  /// the same instant on a phone set to UTC and so a render can pin it.
  DateTime _scheduledAt = CairoDate.now.add(const Duration(hours: 3));

  /// What the person says the load weighs and measures. Empty means the
  /// estimator's figures stand.
  final TextEditingController _weightKg = TextEditingController();
  final TextEditingController _volumeM3 = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _receiverName.dispose();
    _receiverPhone.dispose();
    _dropoffAddress.dispose();
    _orderRef.dispose();
    _driverNote.dispose();
    _internalNote.dispose();
    _weightKg.dispose();
    _volumeM3.dispose();
    super.dispose();
  }

  /// The branch the form opens on: the one the person tapped, when they came
  /// from a branch, otherwise the first one the company has.
  String? _pickBranchId(List<OrgBranch> branches) {
    final String? seed = widget.initialBranchId;
    if (seed != null) {
      for (final OrgBranch branch in branches) {
        if (branch.id == seed && !branch.isArchived) return branch.id;
      }
    }
    return branches.isEmpty ? null : branches.first.id;
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    setState(() => _busy = true);
    try {
      final business = ref.read(businessRepositoryProvider);
      final results = await Future.wait(<Future<Object>>[
        business.branches(orgId),
        business.customers(orgId),
        business.templates(orgId),
        ref.read(quoteRepositoryProvider).zones(),
      ]);
      final List<OrgBranch> branches = results[0] as List<OrgBranch>;
      final List<BusinessCustomer> customers = results[1] as List<BusinessCustomer>;
      final List<ShipmentTemplate> templates = results[2] as List<ShipmentTemplate>;
      final List<Zone> zones = results[3] as List<Zone>;
      setState(() {
        _branches = branches;
        _customers = customers;
        _templates = templates;
        _zones = zones;
        // What the person came here from wins over the default branch.
        _branchId = _pickBranchId(branches);
        final String? seedCustomer = widget.initialCustomerId;
        if (seedCustomer != null) {
          for (final BusinessCustomer customer in customers) {
            if (customer.id == seedCustomer) _customer = customer;
          }
        }
        final String? seedTemplate = widget.initialTemplateId;
        if (seedTemplate != null) {
          for (final ShipmentTemplate template in templates) {
            if (template.id == seedTemplate) {
              _templateId = template.id;
              _loadingHelp = template.loadingHelp;
              if (widget.initialBranchId == null && branches.any((b) => b.id == template.preferredLocationId)) {
                _branchId = template.preferredLocationId;
              }
            }
          }
        }
        _pickupZone = _zoneFor(_branch?.area);
        _busy = false;
      });
      if (_customer != null) _pickCustomer(_customer!);
    } catch (error) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  OrgBranch? get _branch {
    for (final OrgBranch b in _branches) {
      if (b.id == _branchId) return b;
    }
    return null;
  }

  /// The zone that matches the text of a branch or a customer address, so the
  /// dispatcher does not have to pick an area the company already stored.
  Zone? _zoneFor(String? text) {
    if (text == null || text.isEmpty) return null;
    for (final Zone z in _zones) {
      final String name = z.displayName(true);
      if (name.isNotEmpty && (text.contains(name) || name.contains(text))) return z;
    }
    return null;
  }

  void _pickCustomer(BusinessCustomer customer) {
    setState(() {
      _customer = customer;
      _receiverName.text = customer.name;
      _receiverPhone.text = customer.phone;
      final CustomerAddress? address = customer.defaultAddress;
      _dropoffAddress.clear();
      _dropoffZone = null;
      if (address != null) {
        _dropoffAddress.text = '${address.address}، ${address.area}';
        _dropoffZone = _zoneFor(address.area);
      }
    });
  }

  Future<void> _price() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final OrgBranch? branch = _branch;
    if (branch == null) {
      setState(() => _error = l10n.bizNewPickBranch);
      return;
    }
    if (_receiverName.text.trim().length < 2 || _receiverPhone.text.trim().length < 6) {
      setState(() => _error = l10n.bizNewReceiverRequired);
      return;
    }
    if (_pickupZone == null || _dropoffZone == null) {
      setState(() => _error = l10n.bizNewAreaRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Zone pickup = _pickupZone!;
      final List<QuoteItemBody> items = _templateId == null
          ? _pieces.entries
              .where((MapEntry<String, int> e) => e.value > 0)
              .map((MapEntry<String, int> e) => QuoteItemBody(category: e.key, quantity: e.value))
              .toList()
          : (_templates.firstWhere((ShipmentTemplate t) => t.id == _templateId).items
              .map((TemplateItem i) => QuoteItemBody(category: i.category, quantity: i.quantity,
                  lengthCm: i.lengthCm, widthCm: i.widthCm, heightCm: i.heightCm, weightKg: i.weightKg))
              .toList());
      final Quote quote = await ref.read(quoteRepositoryProvider).createQuote(
            QuoteRequestBody(
              pickupZoneId: pickup.id,
              dropoffZoneId: _dropoffZone!.id,
              pickupAddress: branch.fullAddress,
              dropoffAddress: _dropoffAddress.text.trim(),
              scheduledAt: _scheduledAt.toUtc(),
              items: items,
              needsLoadingHelp: _loadingHelp,
              stairsFloors: 0,
              weightKg: _declared(_weightKg.text),
              volumeM3: _declared(_volumeM3.text),
              photoIds: const <String>[],
            ),
          );
      setState(() {
        _quote = quote;
        _step = 2;
        _busy = false;
      });
    } catch (error) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  Future<void> _book() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    final Quote? quote = _quote;
    final OrgBranch? branch = _branch;
    if (orgId == null || quote == null || quote.overflow || branch == null || _busy) return;
    if (!CairoDate.now.isBefore(quote.expiresAt)) {
      await _price();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final BusinessShipment shipment = await ref.read(businessRepositoryProvider).book(
            orgId,
            quoteId: quote.quoteId,
            locationId: branch.id,
            receiverName: _receiverName.text.trim(),
            receiverPhone: _receiverPhone.text.trim(),
            paymentResponsibility: _payment,
            paymentMethod: _payment == 'recipient' ? 'cod' : 'online',
            orderRef: _orderRef.text.trim().isEmpty ? null : _orderRef.text.trim(),
            driverInstructions: _driverNote.text.trim().isEmpty ? null : _driverNote.text.trim(),
            internalNotes: _internalNote.text.trim().isEmpty ? null : _internalNote.text.trim(),
            customerId: _customer?.id,
            saveCustomer: _saveCustomer,
          );
      widget.onBooked(shipment);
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
    if (active != null && !active.can('shipments.create')) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.bizNavNew)),
        body: MovziEmptyState(
          icon: Icons.lock_outline_rounded,
          title: l10n.bizNoPermission,
          body: businessRoleLabel(l10n, active.role),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.bizNavNew),
        leading: _step == 0 ? null : IconButton(
          icon: const BackButtonIcon(),
          onPressed: _busy ? null : () => setState(() {
            _step--;
            _error = null;
            _quote = null;
          }),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: <Widget>[
            _stepHeader(context, l10n),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                child: Text(
                  _error is String ? _error! as String : _error.toString(),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.danger),
                ),
              ),
            if (_step == 0) ..._pickupAndRecipient(context, l10n),
            if (_step == 1) ..._cargo(context, l10n),
            if (_step == 2) ..._review(context, l10n),
          ],
        ),
      ),
    );
  }

  List<Widget> _pickupAndRecipient(BuildContext context, AppLocalizations l10n) {
    final OrgBranch? branch = _selectedBranch();
    return <Widget>[
      BusinessSection(
        title: l10n.bizNewPickup,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: branch == null
              ? Text(l10n.bizNewNoBranches, style: const TextStyle(color: AppColors.inkMuted))
              : _summaryCard(
                  context,
                  icon: branch.kind == 'warehouse'
                      ? Icons.warehouse_outlined
                      : Icons.storefront_outlined,
                  title: branch.name,
                  lines: <String>[
                    branch.fullAddress,
                    if (branch.contactName != null && branch.contactName!.isNotEmpty)
                      '${l10n.bizNewContact}: ${branch.contactName}',
                  ],
                  onChange: () => _chooseBranch(context, l10n),
                ),
        ),
      ),
      if (branch != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: DropdownButtonFormField<Zone>(
            key: ValueKey<String>(branch.id),
            initialValue: _pickupZone,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.isArabic ? 'منطقة التحميل' : 'Pickup area'),
            items: <DropdownMenuItem<Zone>>[
              for (final Zone zone in _zones)
                DropdownMenuItem<Zone>(value: zone, child: Text(zone.displayName(l10n.isArabic))),
            ],
            onChanged: (Zone? zone) => setState(() => _pickupZone = zone),
          ),
        ),
      BusinessSection(
        title: l10n.bizNewSelectedCustomer,
        // One action per thing: the empty state is the button, so the heading does
        // not repeat it.
        action: _customer == null
            ? null
            : TextButton(
                onPressed: () => _chooseCustomer(context, l10n),
                child: Text(l10n.bizNewChange),
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: _customer == null
              ? OutlinedButton.icon(
                  onPressed: () => _chooseCustomer(context, l10n),
                  style: OutlinedButton.styleFrom(
                    // A quiet border, not a black frame: this is a secondary action.
                    side: const BorderSide(color: AppColors.divider),
                    foregroundColor: AppColors.deepGreen,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.person_search_outlined, size: 20),
                  label: Text(l10n.bizNewChooseCustomer),
                )
              : _summaryCard(
                  context,
                  icon: Icons.person_outline,
                  title: _customer!.name,
                  lines: <String>[
                    businessPhone(_customer!.phone),
                    if (_customer!.defaultAddress != null)
                      <String>[
                        _customer!.defaultAddress!.area,
                        _customer!.defaultAddress!.address,
                      ].join(' · '),
                  ],
                  onChange: () => _chooseCustomer(context, l10n),
                ),
        ),
      ),
      BusinessSection(
        title: l10n.bizNewDelivery,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            spacing: AppSpacing.md,
            children: <Widget>[
              TextField(
                controller: _receiverName,
                decoration: InputDecoration(labelText: l10n.bizNewReceiverName),
              ),
              TextField(
                controller: _receiverPhone,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: l10n.bizNewReceiverPhone),
              ),
              TextField(
                controller: _dropoffAddress,
                decoration: InputDecoration(labelText: l10n.bizNewAddress),
              ),
              DropdownButtonFormField<Zone>(
                initialValue: _dropoffZone,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.bizNewArea),
                items: <DropdownMenuItem<Zone>>[
                  for (final Zone zone in _zones)
                    DropdownMenuItem<Zone>(
                      value: zone,
                      child: Text(zone.displayName(l10n.isArabic)),
                    ),
                ],
                onChanged: (Zone? zone) => setState(() => _dropoffZone = zone),
              ),
              SwitchListTile(
                value: _saveCustomer,
                onChanged: (bool v) => setState(() => _saveCustomer = v),
                title: Text(l10n.bizNewSaveCustomer),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ),
      BusinessSection(
        title: l10n.bizNewOrderInfo,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            spacing: AppSpacing.md,
            children: <Widget>[
              TextField(
                controller: _orderRef,
                decoration: InputDecoration(labelText: l10n.bizShipmentsOrderRef),
              ),
              TextField(
                controller: _driverNote,
                decoration: InputDecoration(labelText: l10n.bizNewDriverNote),
              ),
              TextField(
                controller: _internalNote,
                decoration: InputDecoration(labelText: l10n.bizNewInternalNote),
              ),
            ],
          ),
        ),
      ),
      _nextButton(l10n, onPressed: () => setState(() {
        if (_branch == null) {
          _error = l10n.bizNewPickBranch;
        } else if (_receiverName.text.trim().length < 2 || _receiverPhone.text.trim().length < 6) {
          _error = l10n.bizNewReceiverRequired;
        } else if (_pickupZone == null || _dropoffZone == null || _dropoffAddress.text.trim().isEmpty) {
          _error = l10n.bizNewAreaRequired;
        } else {
          _error = null;
          _step = 1;
        }
      })),
    ];
  }

  /// The one title for this flow, and where you are in it.
  Widget _stepHeader(BuildContext context, AppLocalizations l10n) {
    final String name = <String>[
      l10n.bizNewStepOneName,
      l10n.bizNewStepTwoName,
      l10n.bizNewStepThreeName,
    ][_step];
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (int i = 0; i < 3; i++) ...<Widget>[
                Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsetsDirectional.only(end: 4),
                    decoration: BoxDecoration(
                      color: i <= _step ? AppColors.deepGreen : AppColors.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            name,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            l10n.bizNewStepLabel('${_step + 1}'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }

  /// A chosen thing, with everything needed to check it and one way to change it.
  Widget _summaryCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<String> lines,
    required VoidCallback onChange,
  }) {
    return BusinessListCard(
      children: <Widget>[
        BusinessRow(
          icon: icon,
          title: title,
          subtitle: lines.isEmpty ? null : lines.first,
          detail: lines.length > 1 ? lines.sublist(1).join('\n') : null,
          trailing: TextButton(
            onPressed: onChange,
            style: TextButton.styleFrom(minimumSize: const Size(0, 36)),
            child: Text(AppLocalizations.of(context).bizNewChange),
          ),
        ),
      ],
    );
  }

  OrgBranch? _selectedBranch() {
    for (final OrgBranch branch in _branches) {
      if (branch.id == _branchId) return branch;
    }
    return _branches.isEmpty ? null : _branches.first;
  }

  /// A branch is chosen from a searchable sheet, not from a permanent radio list:
  /// a company with twenty branches should not have to scroll past all of them.
  Future<void> _chooseBranch(BuildContext context, AppLocalizations l10n) async {
    final TextEditingController query = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheet) {
          final String q = query.text.trim();
          final List<OrgBranch> rows = _branches
              .where((OrgBranch b) =>
                  q.isEmpty ||
                  b.name.contains(q) ||
                  b.fullAddress.contains(q) ||
                  (b.area ?? '').contains(q))
              .toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.screen,
                right: AppSpacing.screen,
                bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.screen,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    l10n.bizNewChooseBranch,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: query,
                    autofocus: false,
                    onChanged: (_) => setSheet(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        for (final OrgBranch b in rows)
                          ListTile(
                            leading: Icon(b.kind == 'warehouse'
                                ? Icons.warehouse_outlined
                                : Icons.storefront_outlined),
                            title: Text(b.name),
                            subtitle: Text(b.fullAddress),
                            selected: b.id == _branchId,
                            onTap: () {
                              setState(() { _branchId = b.id; _pickupZone = _zoneFor(b.area); });
                              Navigator.of(context).pop();
                            },
                          ),
                        if (rows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(l10n.bizNewNoMatch),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// A customer is searched by name or by phone. The strip of chips this
  /// replaces only worked for a company with three customers and hid the rest.
  Future<void> _chooseCustomer(BuildContext context, AppLocalizations l10n) async {
    final TextEditingController query = TextEditingController();
    String normalise(String value) => value.replaceAll(RegExp(r'[^0-9]'), '');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheet) {
          final String q = query.text.trim();
          final String digits = normalise(q);
          final List<BusinessCustomer> rows = _customers
              .where((BusinessCustomer c) =>
                  q.isEmpty ||
                  c.name.contains(q) ||
                  (digits.isNotEmpty && normalise(c.phone).contains(digits)))
              .toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.screen,
                right: AppSpacing.screen,
                bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.screen,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    l10n.bizNewChooseCustomer,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: query,
                    onChanged: (_) => setSheet(() {}),
                    decoration: InputDecoration(
                      hintText: l10n.bizNewSearchCustomer,
                      prefixIcon: const Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        for (final BusinessCustomer c in rows)
                          ListTile(
                            leading: const Icon(Icons.person_outline),
                            title: Text(c.name),
                            subtitle: Text(businessPhone(c.phone)),
                            selected: c.id == _customer?.id,
                            onTap: () {
                              _pickCustomer(c);
                              Navigator.of(context).pop();
                            },
                          ),
                        if (rows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(l10n.bizNewNoMatch),
                          ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.person_add_alt_1_outlined),
                          title: Text(l10n.bizNewNewCustomer),
                          onTap: () {
                            setState(() {
                              _customer = null;
                              _receiverName.clear();
                              _receiverPhone.clear();
                            });
                            Navigator.of(context).pop();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _cargo(BuildContext context, AppLocalizations l10n) {
    return <Widget>[
      if (_templates.isNotEmpty)
        BusinessSection(
          title: l10n.bizNavTemplates,
          child: Column(
            children: <Widget>[
              for (final ShipmentTemplate template in _templates)
                RadioListTile<String?>(
                  value: template.id,
                  groupValue: _templateId,
                  onChanged: (String? value) => setState(() {
                    _templateId = value;
                    _loadingHelp = value != null && _templates.any((t) => t.id == value && t.loadingHelp);
                  }),
                  title: Text(template.name),
                  subtitle: Text(businessCountLabel(l10n, BusinessCount.pieces, template.pieces)),
                ),
              RadioListTile<String?>(
                value: null,
                groupValue: _templateId,
                onChanged: (String? value) => setState(() {
                    _templateId = value;
                    _loadingHelp = value != null && _templates.any((t) => t.id == value && t.loadingHelp);
                  }),
                title: Text(l10n.bizNewCustomCargo),
              ),
            ],
          ),
        ),
      if (_templateId == null)
        BusinessSection(
          title: l10n.bizNewCargo,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: Column(
              children: <Widget>[
                for (final String category in <String>['boxes', 'furniture', 'appliance', 'other'])
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(_cargoLabel(l10n, category))),
                      IconButton(
                        onPressed: () => setState(() {
                          final int next = (_pieces[category] ?? 0) - 1;
                          _pieces = <String, int>{..._pieces, category: next < 0 ? 0 : next};
                        }),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('${_pieces[category] ?? 0}'),
                      IconButton(
                        onPressed: () => setState(() {
                          _pieces = <String, int>{
                            ..._pieces,
                            category: (_pieces[category] ?? 0) + 1,
                          };
                        }),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                SwitchListTile(
                  value: _loadingHelp,
                  onChanged: (bool v) => setState(() => _loadingHelp = v),
                  title: Text(l10n.bizNewLoadingHelp),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ),
      // The rules are a starting point, not a verdict. A company that knows its
      // own cargo says so here, and the vehicle and the price follow.
      BusinessSection(
        title: l10n.bizNewLoadTitle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _weightKg,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: l10n.bizNewWeight),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _volumeM3,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: l10n.bizNewVolume),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.bizNewLoadHint,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
      ),
      BusinessSection(
        title: l10n.bizNewSchedule,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(l10n),
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(businessDate(l10n, _scheduledAt)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(l10n),
                      icon: const Icon(Icons.schedule_outlined, size: 18),
                      label: Text(businessTime(l10n, _scheduledAt)),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() {
                    _scheduledAt = CairoDate.now.add(const Duration(hours: 3));
                  }),
                  child: Text(l10n.bizNewScheduleAsap),
                ),
              ),
            ],
          ),
        ),
      ),
      _nextButton(l10n, onPressed: _price, label: l10n.bizNewPrice),
    ];
  }

  /// A date and a time, both in the future: a quote priced for the past is not a
  /// quote anybody can book.
  Future<void> _pickDate(AppLocalizations l10n) async {
    final DateTime now = CairoDate.now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(now) ? now : _scheduledAt,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked == null) return;
    setState(() {
      _scheduledAt = DateTime(picked.year, picked.month, picked.day, _scheduledAt.hour,
          _scheduledAt.minute);
    });
  }

  Future<void> _pickTime(AppLocalizations l10n) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked == null) return;
    setState(() {
      _scheduledAt = DateTime(_scheduledAt.year, _scheduledAt.month, _scheduledAt.day,
          picked.hour, picked.minute);
    });
  }

  /// A number the person typed, or null when the field is empty or unusable: an
  /// empty field must not become a declared zero.
  double? _declared(String raw) {
    final double? value = double.tryParse(raw.trim());
    if (value == null || value <= 0) return null;
    return value;
  }

  String _cargoLabel(AppLocalizations l10n, String category) {
    switch (category) {
      case 'boxes':
        return l10n.bizCargoBoxes;
      case 'furniture':
        return l10n.bizCatFurniture;
      case 'appliance':
        return l10n.bizCatAppliances;
      default:
        return l10n.bizCatOther;
    }
  }

  List<Widget> _review(BuildContext context, AppLocalizations l10n) {
    final Quote? quote = _quote;
    if (quote == null) return <Widget>[const SizedBox.shrink()];
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    return <Widget>[
      Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.deepGreen,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.bizNewQuote,
              style: const TextStyle(color: AppColors.lime, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${quote.vehicle.name} · ${quote.distanceKm.toStringAsFixed(1)} ${l10n.bizNewKm}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                MoneyText(
                  quote.total,
                  arabic: arabic,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
            // A load past the largest class is refused by the server when the
            // booking is sent, with the sentence the customer app shows. The
            // screen says it here as well, so the refusal is not the first time
            // anyone hears about it.
            if (quote.overflow)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  l10n.bizNewOverflow,
                  style: const TextStyle(color: AppColors.limeTint),
                ),
              ),
          ],
        ),
      ),
      // What is being ordered, in one place, before the money: the person
      // confirming should not have to remember step one.
      BusinessSection(
        title: l10n.bizNewSummary,
        child: BusinessListCard(
          children: <Widget>[
            BusinessRow(
              icon: Icons.storefront_outlined,
              title: l10n.bizNewPickup,
              subtitle: <String>[
                _branch?.name ?? '',
                businessDateTime(l10n, _scheduledAt),
              ].where((String s) => s.isNotEmpty).join(' · '),
            ),
            BusinessRow(
              icon: Icons.person_pin_circle_outlined,
              title: l10n.bizNewDelivery,
              subtitle: <String>[
                _receiverName.text.trim(),
                _receiverPhone.text.trim(),
                _dropoffAddress.text.trim(),
                _dropoffZone?.displayName(
                      Localizations.localeOf(context).languageCode == 'ar') ??
                    '',
              ].where((String s) => s.isNotEmpty).join(' · '),
            ),
            BusinessRow(
              icon: Icons.inventory_2_outlined,
              title: l10n.bizNewCargoSummary,
              subtitle: _cargoSummary(l10n),
            ),
            if (_orderRef.text.trim().isNotEmpty)
              BusinessRow(
                icon: Icons.tag_rounded,
                title: l10n.bizShipmentOrderRef,
                subtitle: _orderRef.text.trim(),
              ),
          ],
        ),
      ),
      // The server's own lines, unedited: a total with no breakdown asks the
      // person confirming to trust a number they cannot check.
      if (quote.lineItems.isNotEmpty)
        BusinessSection(
          title: l10n.bizNewBreakdown,
          child: BusinessListCard(
            children: <Widget>[
              for (final QuoteLineItem line in quote.lineItems)
                BusinessRow(
                  icon: Icons.receipt_long_outlined,
                  title: _lineLabel(line),
                  trailing: BusinessMoney(
                    amount: line.amount,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              BusinessRow(
                icon: Icons.functions_rounded,
                title: l10n.bizNewTotal,
                trailing: BusinessMoney(
                  amount: quote.total,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      BusinessSection(
        title: l10n.bizNewPayment,
        child: Column(
          children: <Widget>[
            RadioListTile<String>(
              value: 'company',
              groupValue: _payment,
              onChanged: (String? v) => setState(() => _payment = v ?? 'company'),
              title: Text(l10n.bizNewPayCompany),
            ),
            RadioListTile<String>(
              value: 'recipient',
              groupValue: _payment,
              onChanged: (String? v) => setState(() => _payment = v ?? 'recipient'),
              title: Text(l10n.bizNewPayRecipient),
            ),
          ],
        ),
      ),
      // A quotation has a life. Confirming against an expired one would book at a
      // price the server no longer stands behind, so the button becomes the way to
      // ask for a current one.
      if (CairoDate.now.isAfter(quote.expiresAt))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.bizNewQuoteExpired,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.danger),
              ),
              const SizedBox(height: AppSpacing.xs),
              FilledButton(
                onPressed: _busy ? null : _price,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepGreen,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(l10n.bizNewReprice),
              ),
            ],
          ),
        )
      else
        if (!quote.overflow)
          _nextButton(l10n, onPressed: _book, label: l10n.bizNewConfirm),
    ];
  }

  String _lineLabel(QuoteLineItem line) {
    final bool arabic = Localizations.localeOf(context).languageCode == 'ar';
    if (arabic && line.labelAr?.isNotEmpty == true) return line.labelAr!;
    return line.label;
  }

  /// The cargo as one sentence: a saved template by name, or the pieces the
  /// person counted.
  String _cargoSummary(AppLocalizations l10n) {
    if (_templateId != null) {
      for (final ShipmentTemplate template in _templates) {
        if (template.id == _templateId) {
          return '${template.name} · '
              '${businessCountLabel(l10n, BusinessCount.pieces, template.pieces)}';
        }
      }
    }
    final List<String> parts = <String>[
      for (final MapEntry<String, int> entry in _pieces.entries)
        if (entry.value > 0) '${_cargoLabel(l10n, entry.key)} × ${entry.value}',
    ];
    if (_loadingHelp) parts.add(l10n.bizNewLoadingHelp);
    return parts.join(' · ');
  }

  Widget _nextButton(AppLocalizations l10n, {required VoidCallback onPressed, String? label}) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: FilledButton(
        onPressed: _busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.deepGreen,
          minimumSize: const Size.fromHeight(52),
        ),
        child: Text(label ?? l10n.bizOnboardingNext,
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}
