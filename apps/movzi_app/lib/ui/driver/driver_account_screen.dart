import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/driver_areas.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/user.dart';
import '../../data/models/wallet.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_dialog.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/language_sheet.dart';
import '../shared/policy_content.dart';
import '../shared/policy_screens.dart';
import '../shared/section_card.dart';
import '../shared/settings_tile.dart';
import '../shared/status_badge.dart';
import '../shared/wide_page.dart';
import 'areas_screen.dart';
import 'preferences_screen.dart';
import 'onboarding/kyc_screen.dart';
import 'wallet_screen.dart';
import 'widgets/availability_tile.dart';
import '../shared/contact_screen.dart';
import '../shared/help_center_screen.dart';

/// The driver's own account, which is not the customer's account with a
/// different badge.
///
/// A driver needs his papers, his plate, his verification state and his money in
/// one place; the customer's page spent that space on a payment card and a
/// sentence about card payments. The groups below are the eight the review asks
/// for, and every row either opens something real or is not drawn.
class DriverAccountScreen extends ConsumerWidget {
  const DriverAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool arabic = l10n.isArabic;
    final User? user = ref.watch(currentUserProvider);
    final AsyncValue<DriverProfile> profileAsync = ref.watch(driverProfileProvider);
    final DriverProfile? profile = profileAsync.valueOrNull;
    final Wallet? wallet = ref.watch(walletProvider).valueOrNull;
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final List<Widget> groups = <Widget>[
      _myData(context, ref, l10n, user, profile),
      _vehicle(context, ref, l10n, profile),
      _money(context, ref, l10n, wallet),
      _work(context, ref, l10n, profile),
      _appSettings(context, ref, l10n, arabic),
      _help(context, ref, l10n),
      _policies(context, ref, l10n),
      _session(context, ref, l10n),
    ];

    final Widget body = ListView(
      padding: const EdgeInsets.only(
          top: AppSpacing.sm, bottom: AppSpacing.navBarHeight + AppSpacing.md),
      children: <Widget>[
        _header(context, ref, l10n, user, profile),
        const SizedBox(height: AppSpacing.md),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: Column(children: _interleave(groups, 0))),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Column(children: _interleave(groups, 1))),
            ],
          )
        else
          Column(spacing: AppSpacing.md, children: groups),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Text(l10n.appName,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: AppColors.inkMuted)),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myAccountTitle)),
      body: WidePage(maxWidth: AppWide.accountPage, child: body),
    );
  }

  /// Alternate the groups between two columns so each column stays a coherent
  /// run of settings rather than splitting one group in half.
  List<Widget> _interleave(List<Widget> groups, int column) {
    final List<Widget> out = <Widget>[];
    for (int i = column; i < groups.length; i += 2) {
      out.add(groups[i]);
      out.add(const SizedBox(height: AppSpacing.md));
    }
    return out;
  }

  Widget _header(BuildContext context, WidgetRef ref, AppLocalizations l10n, User? user,
      DriverProfile? profile) {
    final TextTheme text = Theme.of(context).textTheme;
    final String name = user?.name?.trim().isNotEmpty == true ? user!.name!.trim() : (user?.phone ?? '—');
    final String initial = name.isEmpty ? '—' : name.characters.first.toUpperCase();
    final StatusTone tone = switch (profile?.kycStatus) {
      KycStatus.approved => StatusTone.success,
      KycStatus.rejected => StatusTone.danger,
      KycStatus.submitted => StatusTone.pending,
      _ => StatusTone.neutral,
    };
    final String verification = switch (profile?.kycStatus) {
      KycStatus.approved => l10n.accountVerified,
      KycStatus.rejected => l10n.accountDocsRejected,
      KycStatus.submitted => l10n.accountUnderReview,
      _ => l10n.accountNeedsUpdate,
    };

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.deepGreen,
              child: Text(initial, style: text.titleLarge?.copyWith(color: AppColors.onDark)),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(isolateValue(name), textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (user != null && user.name?.trim().isNotEmpty == true)
            Text(isolateLtr(user.phone), textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.xxs),
          Center(
            child: StatusBadge(
              label: verification,
              tone: tone,
              icon: tone == StatusTone.success
                  ? Icons.verified_rounded
                  : Icons.pending_outlined,
              dense: true,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(builder: (context, bounds) {
            final actions = <Widget>[
              OutlinedButton.icon(
                onPressed: () => _editProfile(context, ref, l10n, user),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l10n.editProfile, textAlign: TextAlign.center),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => KycScreen(profile: profile ??
                        const DriverProfile(id: '', kycStatus: KycStatus.pendingKyc)),
                  ),
                ),
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: Text(l10n.editPapers, textAlign: TextAlign.center),
              ),
            ];
            if (bounds.maxWidth < 360 || MediaQuery.textScalerOf(context).scale(16) > 18) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.xs, children: actions);
            }
            return Row(spacing: AppSpacing.xs, children: [
              for (final action in actions) Expanded(child: action),
            ]);
          }),
        ],
      ),
    );
  }

  Widget _myData(BuildContext context, WidgetRef ref, AppLocalizations l10n, User? user,
      DriverProfile? profile) {
    return SettingsSection(
      title: l10n.groupMyData,
      children: <Widget>[
        SettingsTile(
          icon: Icons.person_outline_rounded,
          label: l10n.personalData,
          subtitle: user?.name?.trim().isNotEmpty == true ? isolateValue(user!.name!.trim()) : null,
          onTap: () => _editProfile(context, ref, l10n, user),
        ),
        SettingsTile(
          icon: Icons.phone_iphone_rounded,
          label: l10n.phoneChangeTitle,
          value: isolateLtr(user?.phone ?? ''),
          onTap: () => _changePhone(context, ref, l10n, user),
        ),
        SettingsTile(
          icon: Icons.verified_user_outlined,
          label: l10n.accountState,
          value: switch (profile?.kycStatus) {
            KycStatus.approved => l10n.accountVerified,
            KycStatus.rejected => l10n.accountDocsRejected,
            KycStatus.submitted => l10n.accountUnderReview,
            _ => l10n.accountNeedsUpdate,
          },
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => KycScreen(
                  profile: profile ?? const DriverProfile(id: '', kycStatus: KycStatus.pendingKyc)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _vehicle(BuildContext context, WidgetRef ref, AppLocalizations l10n,
      DriverProfile? profile) {
    final VehicleClassInfo? vehicle = VehicleCatalog.byCode(profile?.vehicleCode);
    final List<Widget> papers = <Widget>[];
    for (final MapEntry<String, String> paper in kPaperWireKeys.entries) {
      final KycPaperState? state = profile?.papers[paper.value] ?? profile?.papers[paper.key];
      papers.add(
        SettingsTile(
          icon: _paperIcon(paper.key),
          label: _paperLabel(l10n, paper.key),
          value: state == null ? null : (state.isApproved ? l10n.kycPaperApproved : (state.isRejected ? l10n.kycPaperRejected : l10n.kycPaperPending)),
          destructive: state?.isRejected == true,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => KycScreen(
                  profile: profile ?? const DriverProfile(id: '', kycStatus: KycStatus.pendingKyc)),
            ),
          ),
        ),
      );
    }

    return SettingsSection(
      title: l10n.groupVehicleDocs,
      children: <Widget>[
        SettingsTile(
          icon: Icons.local_shipping_outlined,
          label: l10n.vehicleData,
          value: vehicle == null ? l10n.vehicleMissing : vehicle.name(arabic: l10n.isArabic),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => KycScreen(
                  profile: profile ?? const DriverProfile(id: '', kycStatus: KycStatus.pendingKyc)),
            ),
          ),
        ),
        SettingsTile(
          icon: Icons.pin_outlined,
          label: l10n.plateNumber,
          value: (profile?.plate ?? '').trim().isEmpty ? l10n.plateMissing : isolateValue(profile!.plate!),
        ),
        ...papers,
      ],
    );
  }

  Widget _money(BuildContext context, WidgetRef ref, AppLocalizations l10n, Wallet? wallet) {
    final int withdrawable = (wallet?.balance ?? 0) - (wallet?.pendingPayout ?? 0);
    return SettingsSection(
      title: l10n.groupEarnings,
      children: <Widget>[
        SettingsTile(
          icon: Icons.account_balance_wallet_outlined,
          label: l10n.walletTitle,
          value: wallet == null
              ? null
              : l10n.walletAvailableNow(MoneyFormat.egp(withdrawable < 0 ? 0 : withdrawable, arabic: l10n.isArabic)),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
          ),
        ),
        SettingsTile(
          icon: Icons.receipt_long_outlined,
          label: l10n.earningsHistory,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
          ),
        ),
        SettingsTile(
          icon: Icons.percent_rounded,
          label: l10n.commissionDueRow,
          value: wallet == null
              ? null
              : MoneyFormat.egp(wallet.commissionOwed, arabic: l10n.isArabic),
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
          ),
        ),
        SettingsTile(
          icon: Icons.request_quote_outlined,
          label: l10n.payoutRequestsRow,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(builder: (_) => const WalletScreen()),
          ),
        ),
      ],
    );
  }

  Widget _work(BuildContext context, WidgetRef ref, AppLocalizations l10n, DriverProfile? profile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xxs, 0, AppSpacing.xxs, AppSpacing.xs),
          child: Text(l10n.groupWorkPrefs,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: AppColors.inkMuted, fontWeight: FontWeight.w600)),
        ),
        const DriverAvailabilityTile(compact: true),
        const SizedBox(height: AppSpacing.xs),
        SettingsSection(
          title: null,
          children: <Widget>[
            SettingsTile(
              icon: Icons.map_outlined,
              label: l10n.workAreasTitle,
              value: switch (ref.watch(driverAreasProvider).valueOrNull) {
                null => null,
                final DriverAreas areas when areas.all => l10n.workAreasAll,
                final DriverAreas areas =>
                  l10n.workAreasCount('${areas.zoneIds.length}'),
              },
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const DriverAreasScreen()),
              ),
            ),
            SettingsTile(
              icon: Icons.navigation_outlined,
              label: l10n.driverPrefsRow,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const DriverPreferencesScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _appSettings(BuildContext context, WidgetRef ref, AppLocalizations l10n, bool arabic) {
    return SettingsSection(
      title: l10n.groupAppSettings,
      children: <Widget>[
        SettingsTile(
          icon: Icons.language_rounded,
          label: l10n.language,
          value: arabic ? 'العربية' : 'English',
          onTap: () async {
            final String? code = await showLanguageSheet(context,
                arabic: arabic, title: l10n.languageSheetTitle);
            if (code == null || !context.mounted) return;
            await ref.read(localeProvider.notifier).setLanguage(code);
          },
        ),
        SettingsTile(
          icon: Icons.notifications_none_rounded,
          label: l10n.notifications,
          subtitle: l10n.notificationsBody,
        ),
      ],
    );
  }

  Widget _help(BuildContext context, WidgetRef ref, AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.groupHelpSupport,
      children: <Widget>[
        SettingsTile(
          icon: Icons.help_outline_rounded,
          label: l10n.helpCenter,
          onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(builder: (_) => const HelpCenterScreen(driver: true)),
            ),
        ),
        SettingsTile(
          icon: Icons.report_outlined,
          label: l10n.complaintsRow,
          onTap: () => Navigator.of(context)
              .push<void>(MaterialPageRoute<void>(builder: (_) => const ComplaintsScreen())),
        ),
        SettingsTile(
          icon: Icons.support_agent_rounded,
          label: l10n.contactSupport,
          onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
            ),
        ),
      ],
    );
  }

  Widget _policies(BuildContext context, WidgetRef ref, AppLocalizations l10n) {
    void open(PolicyDoc doc) => Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => PolicyScreen(doc: doc)));
    return SettingsSection(
      title: l10n.groupPolicies,
      children: <Widget>[
        SettingsTile(
            icon: Icons.description_outlined,
            label: l10n.termsRow,
            onTap: () => open(termsDoc)),
        SettingsTile(
            icon: Icons.lock_outline_rounded,
            label: l10n.privacyRow,
            onTap: () => open(privacyPolicy)),
        SettingsTile(
            icon: Icons.event_busy_outlined,
            label: l10n.cancelPolicyRow,
            onTap: () => open(cancellationPolicy)),
        SettingsTile(
          icon: Icons.info_outline_rounded,
          label: l10n.aboutRow,
          onTap: () => showAboutDialog(
            context: context,
            applicationName: l10n.appName,
            applicationVersion: l10n.aboutBody('1.0.0'),
          ),
        ),
      ],
    );
  }

  Widget _session(BuildContext context, WidgetRef ref, AppLocalizations l10n) {
    return SettingsSection(
      title: l10n.groupSession,
      children: <Widget>[
        SettingsTile(
          icon: Icons.logout_rounded,
          label: l10n.logout,
          destructive: true,
          onTap: () async {
            final bool go = await showMovziConfirm(
              context,
              title: l10n.logout,
              message: l10n.logoutConfirmBody,
              confirmLabel: l10n.logout,
              cancelLabel: l10n.cancel,
              tone: DialogTone.danger,
            );
            if (go == true) {
              await ref.read(sessionProvider.notifier).signOut();
            }
          },
        ),
        SettingsTile(
          icon: Icons.person_off_outlined,
          label: l10n.accountDelete,
          destructive: true,
          onTap: () async {
            final bool? go = await showDialog<bool>(
              context: context,
              builder: (BuildContext ctx) => AlertDialog(
                title: Text(l10n.accountDelete),
                content: Text(l10n.accountDeleteBody),
                actions: <Widget>[
                  TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(l10n.accountDeleteConfirm),
                  ),
                ],
              ),
            );
            if (go != true) return;
            final Object? error = await ref.read(sessionProvider.notifier).closeAccount();
            if (error != null && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(errorMessage(context, error))),
              );
            }
          },
        ),
      ],
    );
  }

  static IconData _paperIcon(String key) => switch (key) {
        'idFront' || 'idBack' => Icons.badge_outlined,
        'licence' => Icons.drive_eta_outlined,
        'vehicleRegistration' => Icons.article_outlined,
        _ => Icons.photo_camera_outlined,
      };

  static String _paperLabel(AppLocalizations l10n, String key) => switch (key) {
        'idFront' => l10n.docIdFront,
        'idBack' => l10n.docIdBack,
        'licence' => l10n.docLicence,
        'vehicleRegistration' => l10n.docRegistration,
        _ => l10n.docVehiclePhoto,
      };

  Future<void> _editProfile(
      BuildContext context, WidgetRef ref, AppLocalizations l10n, User? user) async {
    final TextEditingController name = TextEditingController(text: user?.name ?? '');
    final TextEditingController email = TextEditingController(text: user?.email ?? '');
    final bool? save = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(l10n.editProfile),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: l10n.profileNameLabel),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: email,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l10n.profileEmailLabel),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.save)),
        ],
      ),
    );
    if (save != true || !context.mounted) return;
    final Object? error = await ref.read(sessionProvider.notifier).saveProfile(
          name: name.text.trim(),
          email: email.text.trim(),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error == null ? l10n.profileSaved : errorMessage(context, error))),
    );
  }

  /// The number is the login, so it moves through a code sent to the new one.
  Future<void> _changePhone(
      BuildContext context, WidgetRef ref, AppLocalizations l10n, User? user) async {
    final TextEditingController phone = TextEditingController();
    final String? next = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(l10n.phoneChangeTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l10n.phoneChangeBody, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l10n.phoneChangeNew),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(phone.text.trim()),
            child: Text(l10n.phoneChangeSend),
          ),
        ],
      ),
    );
    if (next == null || next.length < 10 || !context.mounted) return;
    try {
      final Map<String, Object?> request =
          await ref.read(sessionProvider.notifier).requestPhoneChange(next);
      final String requestId = '${request['requestId'] ?? request['id'] ?? ''}';
      if (!context.mounted) return;
      final TextEditingController code = TextEditingController();
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text(l10n.phoneChangeCode),
          content: TextField(
            controller: code,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(labelText: l10n.otpLabel),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
            FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.confirm)),
          ],
        ),
      );
      if (confirm != true || !context.mounted) return;
      final Object? error = await ref
          .read(sessionProvider.notifier)
          .verifyPhoneChange(requestId, code.text.trim());
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error == null ? l10n.phoneChanged : errorMessage(context, error))),
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage(context, error))),
      );
    }
  }
}
