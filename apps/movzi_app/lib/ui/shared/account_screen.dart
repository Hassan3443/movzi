import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/user.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'async_state_view.dart';
import 'bidi.dart';
import 'section_card.dart';
import 'wide_page.dart';
import '../driver/onboarding/kyc_screen.dart';

/// The account tab, shared by both apps: who you are, the language switch,
/// and the way out. Small on purpose.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({required this.isDriver, super.key});

  final bool isDriver;



  /// A taken number is the common failure here, and it is the one the API
  /// reports as a bare conflict: say what happened in the user's language
  /// instead of showing the exception.
  String _phoneError(BuildContext context, AppLocalizations l10n, Object error) {
    if (error is ApiException && error.failure == ApiFailure.conflict) {
      return l10n.phoneChangeTaken;
    }
    return errorMessage(context, error);
  }

  /// Two steps: a code to the new number, then the number itself. The old one
  /// keeps working until the code comes back, which is the point of verifying
  /// the number being added rather than the one being replaced.
  Future<void> _changePhone(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    User? user,
  ) async {
    final TextEditingController phone = TextEditingController();
    final TextEditingController code = TextEditingController();
    String? requestId;
    String? error;
    final bool? done = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            Future<void> send() async {
              setState(() => error = null);
              try {
                final Map<String, Object?> result =
                    await ref.read(sessionProvider.notifier).requestPhoneChange(phone.text.trim());
                setState(() => requestId = result['requestId'] as String?);
              } on Object catch (e) {
                setState(() => error = _phoneError(context, l10n, e));
              }
            }

            Future<void> confirm() async {
              if (requestId == null) return;
              final Object? failure = await ref
                  .read(sessionProvider.notifier)
                  .verifyPhoneChange(requestId!, code.text.trim());
              if (failure != null) {
                setState(() => error = _phoneError(context, l10n, failure));
                return;
              }
              if (context.mounted) Navigator.of(context).pop(true);
            }

            return AlertDialog(
              title: Text(l10n.phoneChangeTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.phoneChangeBody, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    enabled: requestId == null,
                    decoration: InputDecoration(labelText: l10n.phoneChangeNew),
                  ),
                  if (requestId != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      autofocus: true,
                      decoration: InputDecoration(labelText: l10n.phoneChangeCode),
                    ),
                  ],
                  if (error != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(error!, style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.danger)),
                  ],
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: requestId == null ? send : confirm,
                  child: Text(requestId == null ? l10n.phoneChangeSend : l10n.phoneChangeConfirm),
                ),
              ],
            );
          },
        );
      },
    );
    phone.dispose();
    code.dispose();
    if (done == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.phoneChanged)));
    }
  }

  /// Editing the two facts this screen owns. The phone is the login and is not
  /// a field here: changing it needs a fresh verification of the new number,
  /// which is its own flow.
  Future<void> _editProfile(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    User? user,
  ) async {
    final TextEditingController name = TextEditingController(text: user?.name ?? '');
    final TextEditingController email = TextEditingController(text: user?.email ?? '');
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            final bool canSave = name.text.trim().length >= 2;
            return AlertDialog(
              title: Text(l10n.editProfile),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: l10n.profileNameLabel,
                      helperText: canSave ? null : l10n.profileNameRequired,
                      errorText: error,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: l10n.profileEmailLabel,
                      helperText: l10n.profileEmailHint,
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: canSave ? () => Navigator.of(context).pop(true) : null,
                  child: Text(l10n.profileSave),
                ),
              ],
            );
          },
        );
      },
    );
    if (save != true) {
      name.dispose();
      email.dispose();
      return;
    }
    final Object? failure = await ref.read(sessionProvider.notifier).saveProfile(
          name: name.text.trim(),
          email: email.text.trim(),
        );
    if (!context.mounted) {
      name.dispose();
      email.dispose();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(failure == null ? l10n.profileSaved : l10n.errUnknown),
      ),
    );
    name.dispose();
    email.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final User? user = ref.watch(currentUserProvider);
    final bool arabic = l10n.isArabic;

    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final Widget profile = SectionCard(
      child: Row(
        children: <Widget>[
          const CircleAvatar(
            radius: AppSpacing.iconStep,
            backgroundColor: AppColors.deepGreen,
            // Deep green on deep green drew an empty disc: the icon has to be
            // the light ink, like every other mark on the brand ground.
            // A person, both roles: the role is on the chip beside the name, and
            // the avatar is the only place the screen shows a face at all.
            child: Icon(Icons.person_rounded, color: AppColors.onDark),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Name and role share a line: the role belongs to the name, not
                // parked at the far edge of the card.
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.micro,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(user?.displayName ?? '—', style: theme.textTheme.titleLarge),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm, vertical: AppSpacing.micro),
                      decoration: BoxDecoration(
                        color: AppColors.deepGreen.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Text(isDriver ? l10n.roleDriver : l10n.roleShipper,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: AppColors.deepGreen)),
                    ),
                  ],
                ),
                Text(isolateLtr(user?.phone ?? ''), style: theme.textTheme.bodySmall),
                if ((user?.email ?? '').trim().isNotEmpty)
                  Text(isolateLtr(user!.email!.trim()),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkMuted)),
                // The number is the login, so it is changed through a code sent
                // to the new one rather than typed over the old one.
                TextButton(
                  onPressed: () => _changePhone(context, ref, l10n, user),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, AppSpacing.md),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: AlignmentDirectional.centerStart,
                  ),
                  child: Text(l10n.phoneChangeTitle, style: theme.textTheme.labelSmall),
                ),
              ],
            ),
          ),
          // Page 11: the name and the optional email are the customer's own, so
          // the card that shows them is where they get changed.
          IconButton(
            onPressed: () => _editProfile(context, ref, l10n, user),
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.editProfile,
          ),
        ],
      ),
    );

    final Widget language = SectionCard(
      title: l10n.language,
      child: Column(
        children: <Widget>[
          // Two rows, not two list tiles: the default tile height plus its vertical
          // padding turned a two-option card into a mostly empty one.
          _LanguageRow(
            label: 'العربية',
            selected: arabic,
            onTap: () => ref.read(localeProvider.notifier).setLanguage('ar'),
          ),
          _LanguageRow(
            label: 'English',
            selected: !arabic,
            onTap: () => ref.read(localeProvider.notifier).setLanguage('en'),
          ),
        ],
      ),
    );

    // One border: the card is the frame and the row is a row, not a button in a
    // box inside a box.
    final Widget session = SectionCard(
      child: InkWell(
        onTap: () async {
          await ref.read(sessionProvider.notifier).signOut();
        },
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: <Widget>[
              const Icon(Icons.logout_rounded,
                  size: AppSpacing.iconMd, color: AppColors.danger),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(l10n.logout,
                    style: theme.textTheme.bodyLarge?.copyWith(color: AppColors.danger)),
              ),
            ],
          ),
        ),
      ),
    );

    // The driver's own facts, which the app already holds: what they drive and
    // where their papers stand. A settings page with only a language switch and
    // a logout is two cards and a hole at a wide window.
    final DriverProfile? driver = isDriver ? ref.watch(driverProfileProvider).valueOrNull : null;
    final Widget vehicle = SectionCard(
      title: l10n.driverVehicleTitle,
      child: Column(
        children: <Widget>[
          DetailRow(
            label: l10n.kycVehicleClass,
            value: driver?.vehicleCode == null
                ? '—'
                : VehicleCatalog.all
                    .firstWhere((VehicleClassInfo info) => info.code == driver!.vehicleCode,
                        orElse: () => VehicleCatalog.all.first)
                    .name(arabic: arabic),
          ),
          DetailRow(label: l10n.kycPlate, value: driver?.plate ?? '—'),
          DetailRow(
            // A label and a value, not "your papers: approved".
            label: l10n.kycStatusLabel,
            value: switch (driver?.kycStatus) {
              KycStatus.approved => l10n.kycApprovedTitle,
              KycStatus.submitted => l10n.kycPendingTitle,
              KycStatus.rejected => l10n.kycRejectedTitle,
              _ => l10n.kycNotStarted,
            },
          ),
          // Approved is not final: a licence is renewed, a plate changes, an ID
          // is lost and replaced. Without this the papers were read-only for the
          // rest of the driver's life.
          if (driver != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => KycScreen(profile: driver),
                  ),
                ),
                icon: const Icon(Icons.badge_outlined),
                label: Text(l10n.editPapers),
              ),
            ),
        ],
      ),
    );


    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      // The version sits at the foot of the page, not at the end of the list:
      // after the cards it reads as a stray line floating in the empty half.
      body: Column(
        children: <Widget>[
          Expanded(
            child: WidePage(
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxl),
          children: <Widget>[
            // Phone: one reading column. Wide: two columns of groups, identity
            // and the way out on the leading side, the language beside them, so
            // the page is composed for the window instead of hugging an edge.
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(children: <Widget>[
                      profile,
                      const SizedBox(height: AppSpacing.md),
                      session,
                    ]),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(children: <Widget>[
                      language,
                      if (isDriver) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        vehicle,
                      ],
                    ]),
                  ),
                ],
              )
            else ...<Widget>[
              profile,
              const SizedBox(height: AppSpacing.md),
              language,
              if (isDriver) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                vehicle,
              ],
              const SizedBox(height: AppSpacing.md),
              session,
            ],
          ],
        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: WidePage(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('MOVZI v1.0.0', style: theme.textTheme.bodySmall),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppColors.deepGreen : AppColors.inkMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
