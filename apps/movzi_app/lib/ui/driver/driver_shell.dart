import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/destination_bar.dart';
import 'driver_account_screen.dart';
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
  _DriverPage _page = _DriverPage.active;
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
    if (active.isEmpty ||
        _page != _DriverPage.active ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ActiveJobScreen(jobId: active.first.id),
      ),
    );
    if (mounted) await ref.read(activeJobsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DestinationShell(
        index: _page.index,
        select: (i) {
          final page = _DriverPage.values[i];
          if (page == _DriverPage.wallet) {
            ref.invalidate(walletProvider);
            ref.invalidate(earningsProvider);
          }
          if (page == _DriverPage.active) ref.read(activeJobsProvider.notifier).refresh();
          setState(() => _page = page);
        },
        pages: [
          (
            icon: Icons.home_rounded,
            label: l.navHome,
            screen: ActiveJobsTab(
              onBrowse: () => setState(() => _page = _DriverPage.offers),
              onAccount: () => setState(() => _page = _DriverPage.account),
            )
          ),
          (icon: Icons.list_alt_rounded, label: l.navOffers, screen: const JobFeedScreen()),
          (
            icon: Icons.account_balance_wallet_rounded,
            label: l.walletTitle,
            screen: const WalletScreen()
          ),
          (
            icon: Icons.person_rounded,
            label: l.myAccountTitle,
            screen: const DriverAccountScreen()
          ),
        ]);
  }
}

enum _DriverPage { active, offers, wallet, account }
