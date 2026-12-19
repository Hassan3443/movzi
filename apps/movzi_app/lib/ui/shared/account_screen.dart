import 'package:movzi_app/core/material.dart';
import 'package:movzi_app/core/formatting/money_format.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/job.dart';
import '../../data/models/user.dart';
import '../../data/models/wallet.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'async_state_view.dart';
import 'policy_content.dart';
import 'policy_screens.dart';
import 'bidi.dart';
import 'section_card.dart';
import 'wide_page.dart';
import '../driver/onboarding/kyc_screen.dart';
import '../driver/wallet_screen.dart';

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

  /// Closing the account. Signing out is leaving the app; this is giving it up,
  /// and the two blockers are the ones that would leave someone else stranded:
  /// a move that has not finished, and money still owed.
  Future<void> _deleteAccount(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    // What the client already knows, so the button never invites a tap the app
    // is about to refuse. The API stays the authority: if it refuses anyway,
    // the same sentence appears and the button goes dead.
    const Set<JobStatus> finished = <JobStatus>{
      JobStatus.completed,
      JobStatus.cancelled,
      JobStatus.expired,
    };
    final List<Job> mine = <Job>[
      ...ref.read(shipperJobsProvider).jobs,
      if (isDriver) ...ref.read(activeJobsProvider).jobs,
    ];
    final bool openMove = mine.any((Job job) => !finished.contains(job.status));
    final Wallet? walletNow = isDriver ? ref.read(walletProvider).valueOrNull : null;
    final bool owesMoney =
        walletNow != null && (walletNow.pendingPayout > 0 || walletNow.commissionOwed > 0);
    String? error = openMove
        ? l10n.accountDeleteBlockedMove
        : owesMoney
            ? l10n.accountDeleteBlockedMoney
            : null;
    bool blocked = error != null;
    await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            Future<void> close() async {
              setState(() => error = null);
              final Object? failure = await ref.read(sessionProvider.notifier).closeAccount();
              if (failure == null) {
                if (context.mounted) Navigator.of(context).pop(true);
                return;
              }
              setState(() {
                blocked = true;
                error = failure is ApiException && failure.code == 'open_move'
                    ? l10n.accountDeleteBlockedMove
                    : failure is ApiException && failure.code == 'money_owed'
                        ? l10n.accountDeleteBlockedMoney
                        : errorMessage(context, failure);
              });
            }

            return AlertDialog(
              title: Text(l10n.accountDelete),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.accountDeleteBody, style: Theme.of(context).textTheme.bodySmall),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(error!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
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
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: blocked ? null : close,
                  child: Text(l10n.accountDeleteConfirm),
                ),
              ],
            );
          },
        );
      },
    );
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
                final String message = _phoneError(context, l10n, e);
                if (!context.mounted) return;
                setState(() => error = message);
                announceError(context, message);
              }
            }

            Future<void> confirm() async {
              if (requestId == null) return;
              final Object? failure = await ref
                  .read(sessionProvider.notifier)
                  .verifyPhoneChange(requestId!, code.text.trim());
              if (failure != null) {
                if (!context.mounted) return;
                final String message = _phoneError(context, l10n, failure);
                setState(() => error = message);
                announceError(context, message);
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
                  // A zero-width space after the @ lets a narrow card break the
                  // address there instead of mid-domain ("example.c / om").
                  Text(isolateLtr(user!.email!.trim().replaceFirst('@', '@\u200B')),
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

    // Help and the policies in one place, with the version line inside it. The
    // version used to float at the foot of the page, where it printed on top of
    // the last card once the content got long.
    Widget linkRow(String label, PolicyDoc? doc) {
      return InkWell(
        onTap: doc == null
            ? null
            : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => PolicyScreen(doc: doc)),
                ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              const Icon(Icons.chevron_left_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      );
    }

    final Widget help = SectionCard(
      title: arabic ? 'المساعدة والسياسات' : 'Help and policies',
      child: Column(
        children: <Widget>[
          linkRow(helpDoc.title(arabic), helpDoc),
          if (!isDriver)
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ComplaintsScreen()),
              ),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(arabic ? 'الشكاوى السابقة' : 'Previous complaints',
                          style: theme.textTheme.bodyLarge),
                    ),
                    const Icon(Icons.chevron_left_rounded, color: AppColors.inkMuted),
                  ],
                ),
              ),
            ),
          linkRow(privacyPolicy.title(arabic), privacyPolicy),
          linkRow(cancellationPolicy.title(arabic), cancellationPolicy),
          linkRow(termsDoc.title(arabic), termsDoc),
          linkRow(contactDoc.title(arabic), contactDoc),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('MOVZI v1.0.0',
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
        ],
      ),
    );

    // Two ways out, kept apart: signing out is leaving the app, closing the
    // account is giving it up. They used to be one row, which is how someone
    // signs out to "delete" and comes back to everything still there.
    final Widget session = SectionCard(
      child: Column(
        children: <Widget>[
          InkWell(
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
          const Divider(height: AppSpacing.md),
          InkWell(
            onTap: () => _deleteAccount(context, ref, l10n),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.person_off_outlined,
                      size: AppSpacing.iconMd, color: AppColors.inkMuted),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(l10n.accountDelete,
                        style: theme.textTheme.bodyLarge
                            ?.copyWith(color: AppColors.inkMuted)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final Wallet? wallet = isDriver ? ref.watch(walletProvider).valueOrNull : null;

    // What paying means here, said once. There is no card on file and no
    // provider behind this app yet, so the page states the two methods that do
    // exist instead of offering toggles that would control nothing. A driver
    // also gets the wallet, because that is where their money actually is.
    final Widget payment = SectionCard(
      title: l10n.payTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.payments_outlined, size: AppSpacing.iconMd, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(l10n.payCod, style: theme.textTheme.bodyLarge)),
            ],
          ),
          // One method, because one method is what the app can take: cash at the
          // door. Card payment is not live, and the booking screen says so; a
          // card that listed online beside that line would contradict it.
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.iconMd + AppSpacing.sm),
            child: Text(l10n.payOnlineHint,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.payUpdates,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
          if (isDriver) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            DetailRow(
              label: l10n.walletBalance,
              value: wallet == null ? '—' : MoneyFormat.egp(wallet.balance, arabic: arabic),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (BuildContext context) => const WalletScreen()),
                ),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(l10n.walletStatement),
              ),
            ),
          ],
        ],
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
          // What the driver is judged by and what he has done, on the page he
          // opens to check his own account.
          if (driver != null && driver.ratingAvg > 0)
            DetailRow(
              label: arabic ? 'التقييم' : 'Rating',
              value: driver.ratingAvg.toStringAsFixed(1),
            ),
          if (driver != null)
            DetailRow(
              label: arabic ? 'نقلات مكتملة' : 'Completed moves',
              value: '${driver.jobsCompleted}',
            ),
          if ((driver?.photoUrl ?? '').trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  // A photo that fails to load used to leave nothing at all: the
                  // driver saw a gap where his own picture should be and no
                  // reason for it. The tile keeps its size and says so.
                  child: Image.network(
                    driver!.photoUrl!.trim(),
                    width: 120,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
                      return Container(
                        width: 120,
                        height: 80,
                        color: AppColors.greenTint,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Icon(Icons.person_outline_rounded,
                                size: AppSpacing.iconMd, color: AppColors.inkMuted),
                            Text(
                              l10n.photoMissing,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: AppColors.inkMuted,
                                  ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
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
              maxWidth: AppWide.accountPage,
        child: ListView(
          padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.navBarHeight + AppSpacing.md),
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
                      payment,
                      const SizedBox(height: AppSpacing.md),
                      help,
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
              payment,
              const SizedBox(height: AppSpacing.md),
              language,
              if (isDriver) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                vehicle,
              ],
              const SizedBox(height: AppSpacing.md),
              help,
              const SizedBox(height: AppSpacing.md),
              session,
            ],
          ],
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
