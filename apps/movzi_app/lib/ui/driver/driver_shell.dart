import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/driver_profile.dart';
import '../../data/state/driver_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/account_screen.dart';
import '../shared/async_state_view.dart';
import 'active_jobs_tab.dart';
import 'job_feed_screen.dart';
import 'onboarding/kyc_screen.dart';
import 'wallet_screen.dart';

/// The driver app's frame. An unapproved driver never sees a feed: the shell
/// shows the KYC screen instead, because every button on a feed would fail
/// with a 403 and that is not a thing to discover by tapping.
class DriverShell extends ConsumerWidget {
  const DriverShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<DriverProfile> profile = ref.watch(driverProfileProvider);

    return AsyncStateView<DriverProfile>(
      value: profile,
      loadingLabel: l10n.loading,
      onRetry: () => ref.read(driverProfileProvider.notifier).load(),
      builder: (BuildContext context, DriverProfile data) {
        if (!data.canTakeJobs) {
          return KycScreen(profile: data);
        }
        return const _DriverTabs();
      },
    );
  }
}

class _DriverTabs extends StatefulWidget {
  const _DriverTabs();

  @override
  State<_DriverTabs> createState() => _DriverTabsState();
}

class _DriverTabsState extends State<_DriverTabs> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const <Widget>[
          JobFeedScreen(),
          ActiveJobsTab(),
          WalletScreen(),
          AccountScreen(isDriver: true),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.limeTint,
          height: 76,
          labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
            Theme.of(context).textTheme.labelMedium,
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (int value) => setState(() => _index = value),
          destinations: <Widget>[
            NavigationDestination(
              icon: const Icon(Icons.list_alt_rounded, size: 28),
              selectedIcon: const Icon(Icons.list_alt_rounded,
                  size: 28, color: AppColors.deepGreen),
              label: l10n.feedTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.local_shipping_outlined, size: 28),
              selectedIcon: const Icon(Icons.local_shipping_rounded,
                  size: 28, color: AppColors.deepGreen),
              label: l10n.myActiveJobs,
            ),
            NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 28),
              selectedIcon: const Icon(Icons.account_balance_wallet_rounded,
                  size: 28, color: AppColors.deepGreen),
              label: l10n.walletTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded, size: 28),
              selectedIcon: const Icon(Icons.person_rounded,
                  size: 28, color: AppColors.deepGreen),
              label: l10n.accountTitle,
            ),
          ],
        ),
      ),
    );
  }
}
