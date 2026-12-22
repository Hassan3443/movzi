import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/models/user.dart';
import '../../data/state/session_controller.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/brand_mark.dart';
import '../shared/movzi_page_header.dart';
import 'business_common.dart';

/// "هتستخدم موڤزي في إيه؟" (section 4).
///
/// The first thing a new account sees. Two doors, each fully tappable, with the
/// business one leading into onboarding rather than into the customer home.
/// The driver link is only drawn when there is a real driver build to send
/// someone to; a link to a store page that does not exist is the fake button the
/// spec forbids, so it is absent until the driver application is published.
class BusinessChoiceScreen extends ConsumerStatefulWidget {
  const BusinessChoiceScreen({required this.onChosen, super.key});

  final void Function(BusinessChoice choice) onChosen;

  @override
  ConsumerState<BusinessChoiceScreen> createState() => _BusinessChoiceScreenState();
}

enum BusinessChoice { personal, business }

class _BusinessChoiceScreenState extends ConsumerState<BusinessChoiceScreen> {
  BusinessChoice? _selected;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SessionState session = ref.watch(sessionProvider);
    return Scaffold(
      backgroundColor: AppColors.offWhite,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: <Widget>[
            // The brand, then one question. The screen used to open on a bare
            // heading with a person's name under it, which told a new account
            // nothing about what it was choosing between.
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const MovziMark(size: 44),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.bizChoiceTitle,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700, height: 1.35),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.bizChoiceIntro,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppColors.inkMuted, height: 1.6),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: Column(
                children: <Widget>[
                  _option(
                    context,
                    choice: BusinessChoice.personal,
                    icon: Icons.home_rounded,
                    title: l10n.bizChoicePersonalTitle,
                    body: l10n.bizChoicePersonalBody,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _option(
                    context,
                    choice: BusinessChoice.business,
                    icon: Icons.storefront_rounded,
                    title: l10n.bizChoiceBusinessTitle,
                    body: l10n.bizChoiceBusinessBody,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: _selected == null
                        ? null
                        : () => widget.onChosen(_selected!),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.deepGreen,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      l10n.bizChoiceContinue,
                                  ),
                  ),
                  TextButton(
                    onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                    child: Text(l10n.bizChoiceHaveAccount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context, {
    required BusinessChoice choice,
    required IconData icon,
    required String title,
    required String body,
  }) {
    final bool selected = _selected == choice;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _selected = choice),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.deepGreen : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: selected ? AppColors.greenTint : AppColors.offWhite,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.deepGreen, size: 28),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.deepGreen : AppColors.divider,
            ),
          ],
        ),
      ),
    );
  }
}

/// Business onboarding (section 5): three short steps, then one transactional
/// request. Nothing is required that a small Egyptian business would not have to
/// hand: a name, a category, where it loads from, and roughly how much it moves.
class BusinessOnboardingScreen extends ConsumerStatefulWidget {
  const BusinessOnboardingScreen({required this.onCreated, this.onCancel, super.key});

  final void Function(BusinessWorkspace workspace) onCreated;
  final VoidCallback? onCancel;

  @override
  ConsumerState<BusinessOnboardingScreen> createState() => _BusinessOnboardingScreenState();
}

class _BusinessOnboardingScreenState extends ConsumerState<BusinessOnboardingScreen> {
  int _step = 0;
  bool _busy = false;
  Object? _error;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _businessName = TextEditingController();
  final TextEditingController _governorate = TextEditingController(text: 'القاهرة');
  final TextEditingController _area = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _branches = TextEditingController();
  String _category = 'furniture';
  String _volume = 'unknown';
  final Set<String> _cargo = <String>{'furniture'};

  @override
  void initState() {
    super.initState();
    final SessionState session = ref.read(sessionProvider);
    _name.text = session.user?.displayName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _businessName.dispose();
    _governorate.dispose();
    _area.dispose();
    _address.dispose();
    _branches.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final BusinessWorkspace created =
          await ref.read(workspaceControllerProvider.notifier).createOrganization(
                name: _businessName.text.trim(),
                category: _category,
                governorate: _governorate.text.trim(),
                area: _area.text.trim(),
                address: _address.text.trim(),
                branchName: l10n.bizOnboardingMainBranch,
                contactName: _name.text.trim(),
                email: _email.text.trim().isEmpty ? null : _email.text.trim(),
                monthlyVolume: _volume,
                cargoCategories: _cargo.toList(),
                branchesDeclared: int.tryParse(_branches.text.trim()),
              );
      widget.onCreated(created);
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
    final SessionState session = ref.watch(sessionProvider);
    final List<String> steps = <String>[
      l10n.bizOnboardingStep1,
      l10n.bizOnboardingStep2,
      l10n.bizOnboardingStep3,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(steps[_step]),
        leading: _step == 0
            ? (widget.onCancel == null ? null : IconButton(
                onPressed: widget.onCancel, icon: const Icon(Icons.close_rounded)))
            : IconButton(
                onPressed: () => setState(() => _step -= 1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: <Widget>[
            LinearProgressIndicator(
              value: (_step + 1) / 3,
              minHeight: 3,
              backgroundColor: AppColors.greenTint,
              color: AppColors.deepGreen,
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, 0),
              child: Text(
                l10n.bizNewStepLabel('${_step + 1}'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.inkMuted),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Text(
                  l10n.bizOnboardingFailed,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            if (_step == 0)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: _name,
                      decoration: InputDecoration(labelText: l10n.bizOnboardingName),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      enabled: false,
                      controller: TextEditingController(text: session.user?.phone ?? ''),
                      decoration: InputDecoration(labelText: l10n.bizOnboardingPhone),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(labelText: l10n.bizOnboardingEmail),
                    ),
                  ],
                ),
              ),
            if (_step == 1)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: _businessName,
                      decoration: InputDecoration(labelText: l10n.bizOnboardingBusinessName),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: InputDecoration(labelText: l10n.bizOnboardingCategory),
                      items: <DropdownMenuItem<String>>[
                        for (final String category in <String>[
                          'furniture',
                          'appliances',
                          'wholesale',
                          'ecommerce',
                          'factory',
                          'warehouse',
                          'equipment',
                          'other',
                        ])
                          DropdownMenuItem<String>(
                            value: category,
                            child: Text(businessCategoryLabel(l10n, category)),
                          ),
                      ],
                      onChanged: (String? value) =>
                          setState(() => _category = value ?? 'furniture'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _governorate,
                            decoration:
                                InputDecoration(labelText: l10n.bizOnboardingGovernorate),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: TextField(
                            controller: _area,
                            decoration: InputDecoration(labelText: l10n.bizOnboardingArea),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _address,
                      decoration: InputDecoration(labelText: l10n.bizOnboardingAddress),
                    ),
                  ],
                ),
              ),
            if (_step == 2)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.bizOnboardingVolume,
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    DropdownButtonFormField<String>(
                      initialValue: _volume,
                      items: <DropdownMenuItem<String>>[
                        for (final String volume in <String>[
                          '1-5',
                          '6-20',
                          '21-50',
                          '51-100',
                          '100+',
                          'unknown',
                        ])
                          DropdownMenuItem<String>(
                            value: volume,
                            child: Text(_volumeLabel(l10n, volume)),
                          ),
                      ],
                      onChanged: (String? value) =>
                          setState(() => _volume = value ?? 'unknown'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(l10n.bizOnboardingCargo,
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: <Widget>[
                        for (final String category in <String>[
                          'furniture',
                          'appliances',
                          'wholesale',
                          'boxes',
                          'equipment',
                        ])
                          FilterChip(
                            label: Text(businessCategoryLabel(l10n, category)),
                            selected: _cargo.contains(category),
                            onSelected: (bool selected) => setState(() {
                              if (selected) {
                                _cargo.add(category);
                              } else {
                                _cargo.remove(category);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _branches,
                      keyboardType: TextInputType.number,
                      decoration:
                          InputDecoration(labelText: l10n.bizOnboardingBranches),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      // The action sits in a footer, not at the end of a scrolling list: on a
      // phone the keyboard would otherwise cover the button that moves the form
      // on, which is the one thing a person is looking for.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.screen,
            right: AppSpacing.screen,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.sm,
            top: AppSpacing.xs,
          ),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : () {
                      if (_step < 2) {
                        if (_step == 1 && _businessName.text.trim().length < 2) {
                          setState(() => _error = l10n.bizOnboardingFailed);
                          return;
                        }
                        setState(() {
                          _step += 1;
                          _error = null;
                        });
                      } else {
                        _create();
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.deepGreen,
                elevation: 0,
              ),
              child: Text(
                _step == 2 ? l10n.bizOnboardingCreate : l10n.bizOnboardingNext,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _volumeLabel(AppLocalizations l10n, String volume) {
    switch (volume) {
      case '1-5':
        return l10n.bizVol1to5;
      case '6-20':
        return l10n.bizVol6to20;
      case '21-50':
        return l10n.bizVol21to50;
      case '51-100':
        return l10n.bizVol51to100;
      case '100+':
        return l10n.bizVol100plus;
      default:
        return l10n.bizVolUnknown;
    }
  }
}
