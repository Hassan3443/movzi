import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/brand_mark.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_card.dart';
import '../shared/offline_banner.dart';
import '../shared/wide_page.dart';
import 'active_job_screen.dart';
import 'widgets/availability_tile.dart';
import 'widgets/home_panels.dart';

/// The driver's home: what he is driving now, whether he is taking work, and
/// what today has paid so far.
///
/// It used to be an empty state and a heading. A driver opening the app between
/// loads saw «مفيش نقلة جارية» and nothing else - no way to see whether he was
/// even visible to customers, no way to know what the day had earned, and one
/// button to a list that might be empty. The screen now leads with the job if
/// there is one and the switch if there is not.
class ActiveJobsTab extends ConsumerStatefulWidget {
  const ActiveJobsTab({required this.onBrowse, this.onAccount, super.key});

  final VoidCallback onBrowse;
  final VoidCallback? onAccount;

  @override
  ConsumerState<ActiveJobsTab> createState() => _ActiveJobsTabState();
}

class _ActiveJobsTabState extends ConsumerState<ActiveJobsTab> {
  /// The load picked in the list on a wide window.
  String? _selectedId;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(activeJobsProvider.notifier).refresh();
      ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    });
  }

  Future<void> _open(Job job) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => ActiveJobScreen(jobId: job.id)),
    );
    if (!mounted) return;
    await ref.read(activeJobsProvider.notifier).refresh();
    ref.invalidate(todayEarningsProvider);
  }

  Future<void> _startReceiving() async {
    if (_starting) return;
    setState(() => _starting = true);
    await ref.read(driverProfileProvider.notifier).load();
    if (!mounted) return;
    setState(() => _starting = false);
    final bool available = ref.read(driverProfileProvider).valueOrNull?.available ?? false;
    if (available) {
      widget.onBrowse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState jobs = ref.watch(activeJobsProvider);
    final List<Job> active = jobs.active;
    final bool available = ref.watch(driverProfileProvider).valueOrNull?.available ?? false;
    final int offers = ref.watch(driverJobsProvider).offered.length;
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final Job? lead = active.isEmpty
        ? null
        : active.firstWhere((Job job) => job.id == _selectedId, orElse: () => active.first);
    final List<Job> others = active.where((Job job) => job.id != lead?.id).toList(growable: false);

    final Widget header = _DriverHomeHeader(onAccount: widget.onAccount);

    final Widget leadBlock = !jobs.loadedOnce && jobs.error == null
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: LoadingView(),
          )
        : jobs.error != null && jobs.jobs.isEmpty
            ? ErrorView(
                message: errorMessage(context, jobs.error!),
                onRetry: () => ref.read(activeJobsProvider.notifier).refresh(),
              )
            : lead == null
                ? (available
                    // Offline has no card of its own: the availability tile is
                    // the one control, and a second card telling the driver to
                    // press it was the duplication Hassan cut.
                    ? DriverHomeEmpty(
                        available: true,
                        hasOffers: offers > 0,
                        offersCount: offers,
                        busy: _starting,
                        onSeeRequests: widget.onBrowse,
                        onStartReceiving: _startReceiving,
                      )
                    : const SizedBox.shrink())
                : DriverActiveMoveCard(job: lead, onOpen: () => _open(lead));

    final Widget main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        leadBlock,
        const SizedBox(height: AppSpacing.md),
        const DriverDailySummary(),
        if (others.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(l10n.activeMovesTitle,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: AppColors.deepGreen)),
          ),
          for (final Job job in others)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: JobCard(
                job: job,
                arabic: l10n.isArabic,
                showPayout: true,
                onTap: () => _open(job),
              ),
            ),
        ],
      ],
    );

    final Widget side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const DriverAvailabilityTile(),
        const SizedBox(height: AppSpacing.md),
        _QuickLinks(onBrowse: widget.onBrowse, onAccount: widget.onAccount),
      ],
    );

    final Widget body = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.navBarHeight + AppSpacing.md,
      ),
      children: <Widget>[
        const OfflineBanner(),
        header,
        const SizedBox(height: AppSpacing.xs),
        if (wide)
          DashboardPage(main: main, side: side)
        else ...<Widget>[
          const DriverAvailabilityTile(),
          const SizedBox(height: AppSpacing.md),
          main,
        ],
      ],
    );

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () async {
          await ref.read(activeJobsProvider.notifier).refresh();
          await ref.read(driverProfileProvider.notifier).load();
          ref.invalidate(todayEarningsProvider);
        },
        child: SafeArea(
          bottom: false,
          child: WidePage(padding: EdgeInsets.zero, child: body),
        ),
      ),
    );
  }
}

/// The brand and the driver's own name, with the account one tap away. No page
/// title: the greeting is the title on a home screen.
class _DriverHomeHeader extends ConsumerWidget {
  const _DriverHomeHeader({this.onAccount});

  final VoidCallback? onAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String name = ref.watch(currentUserProvider)?.name?.trim() ?? '';
    // The name is the driver's own, in whatever script they typed it. Isolated
    // so a right-to-left name inside the English sentence keeps its own order
    // instead of dragging the comma and the sentence around with it.
    final String greeting = name.isEmpty
        ? l10n.driverGreetingPlain
        : l10n.driverGreetingTitle('\u2068$name\u2069');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          const MovziMark(size: 36, color: AppColors.deepGreen),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Two lines: "Welcome," plus a full name does not fit one line
                // beside the mark and the account button.
                Text(greeting,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                Text(l10n.driverHomeTitle,
                    style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          if (onAccount != null)
            IconButton(
              onPressed: onAccount,
              tooltip: l10n.myAccountTitle,
              icon: const Icon(Icons.person_outline_rounded),
            ),
        ],
      ),
    );
  }
}

/// The two places a driver goes from home besides the job itself.
class _QuickLinks extends StatelessWidget {
  const _QuickLinks({required this.onBrowse, this.onAccount});

  final VoidCallback onBrowse;
  final VoidCallback? onAccount;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _QuickLink(
          icon: Icons.list_alt_rounded,
          label: l10n.requestsTitle,
          onTap: onBrowse,
        ),
        if (onAccount != null)
          _QuickLink(
            icon: Icons.account_balance_wallet_rounded,
            label: l10n.walletTitle,
            onTap: onAccount!,
          ),
      ],
    );
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: AppColors.deepGreen),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(label,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.chevron_left_rounded, color: AppColors.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
