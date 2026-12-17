import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/driver_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import 'active_job_screen.dart';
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

class _DriverTabs extends ConsumerStatefulWidget {
  const _DriverTabs();

  @override
  ConsumerState<_DriverTabs> createState() => _DriverTabsState();
}

class _DriverTabsState extends ConsumerState<_DriverTabs> {
  int _index = 0;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreActiveJob());
  }

  /// A driver who reloads while carrying a load lands back on it. The app runs as a
  /// phone app and as a web page, and both get reopened mid-move; without this the
  /// driver saw the feed and had to find the job in the second tab.
  Future<void> _restoreActiveJob() async {
    if (_restored || !mounted) {
      return;
    }
    _restored = true;
    await ref.read(activeJobsProvider.notifier).refresh();
    if (!mounted) {
      return;
    }
    final List<Job> active = ref.read(activeJobsProvider).active;
    if (active.isEmpty || _index != 0 || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _index = 1);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ActiveJobScreen(jobId: active.first.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          const JobFeedScreen(),
          ActiveJobsTab(onBrowse: () => setState(() => _index = 0)),
          const WalletScreen(),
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
              selectedIcon:
                  const Icon(Icons.list_alt_rounded, size: 28, color: AppColors.deepGreen),
              label: l10n.feedTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.local_shipping_outlined, size: 28),
              selectedIcon:
                  const Icon(Icons.local_shipping_rounded, size: 28, color: AppColors.deepGreen),
              label: l10n.myActiveJobs,
            ),
            NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 28),
              selectedIcon: const Icon(Icons.account_balance_wallet_rounded,
                  size: 28, color: AppColors.deepGreen),
              label: l10n.walletTitle,
            ),
          ],
        ),
      ),
    );
  }
}
