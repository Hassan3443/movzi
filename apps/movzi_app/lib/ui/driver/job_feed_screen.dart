import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/job.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_card.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/wide_page.dart';
import 'active_job_screen.dart';
import 'widgets/availability_tile.dart';
import 'widgets/request_card.dart';

/// How the queue is ordered. Every option here is decided by data the server
/// sends; distance-to-pickup is not offered because the app does not know the
/// driver's live position on this screen and a made-up ranking is worse than
/// none.
enum _FeedSort { newest, highest, pickupTime }

/// What is on offer, built for comparing one request against the next.
class JobFeedScreen extends ConsumerStatefulWidget {
  const JobFeedScreen({super.key});

  @override
  ConsumerState<JobFeedScreen> createState() => _JobFeedScreenState();
}

class _JobFeedScreenState extends ConsumerState<JobFeedScreen> {
  String? _accepting;
  Timer? _poll;
  _FeedSort _sort = _FeedSort.newest;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    });
    // A driver is not going to pull a list down with a van key in their hand,
    // so the feed refreshes itself while it is open and the driver is receiving.
    _poll = Timer.periodic(AppContent.feedPoll, (_) {
      if (!mounted) return;
      final DriverProfile? profile = ref.read(driverProfileProvider).valueOrNull;
      if (profile?.available != true) return;
      ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _accept(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool available = ref.read(driverProfileProvider).valueOrNull?.available ?? false;
    if (!available) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.enableRequestsFirst)));
      return;
    }
    setState(() => _accepting = job.id);
    final Job? accepted = await ref.read(jobDetailProvider(job.id).notifier).accept();
    if (!mounted) return;
    setState(() => _accepting = null);
    if (accepted == null) {
      final Object? reason = ref.read(jobDetailProvider(job.id).notifier).lastError;
      final String message = _acceptMessage(l10n, reason);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
      return;
    }
    ref.read(driverJobsProvider.notifier).replace(accepted);
    ref.read(activeJobsProvider.notifier).replace(accepted);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => ActiveJobScreen(jobId: accepted.id)),
    );
    if (!mounted) return;
    await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    ref.invalidate(todayEarningsProvider);
  }

  /// A refusal has three shapes a driver can act on differently: someone else
  /// took it, it expired, or the request never reached the server.
  String _acceptMessage(AppLocalizations l10n, Object? error) {
    final String raw = '${error ?? ''}'.toLowerCase();
    if (raw.contains('taken') || raw.contains('another')) return l10n.requestTaken;
    if (raw.contains('expire') || raw.contains('no longer')) return l10n.requestGone;
    if (error == null) return l10n.acceptFailed;
    return errorMessage(context, error);
  }

  Future<void> _bid(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    String amount = '';
    String? error;
    bool busy = false;
    final bool? sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => StatefulBuilder(
        builder: (BuildContext context, StateSetter update) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            scrollable: true,
            title: Text(l10n.bidJob),
            content: TextField(
              enabled: !busy,
              autofocus: true,
              textDirection: TextDirection.ltr,
              onChanged: (String value) => amount = value,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: l10n.bidAmount, hintText: l10n.bidAmountHint, errorText: error),
            ),
            actions: <Widget>[
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(dialog), child: Text(l10n.cancel)),
              PrimaryActionButton(
                label: l10n.bidSubmit,
                busy: busy,
                onPressed: () async {
                  final int? parsed = int.tryParse(amount.trim());
                  if (parsed == null || parsed <= 0) {
                    update(() => error = l10n.bidInvalid);
                    return;
                  }
                  update(() {
                    busy = true;
                    error = null;
                  });
                  final Job? updated = await ref.read(jobDetailProvider(job.id).notifier).bid(parsed);
                  if (!dialog.mounted) return;
                  if (updated == null) {
                    update(() {
                      busy = false;
                      error = l10n.bidFailed;
                    });
                  } else {
                    Navigator.pop(dialog, true);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && sent == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.bidPlaced)));
    }
  }

  List<Job> _sorted(List<Job> offers) {
    final List<Job> copy = List<Job>.of(offers);
    switch (_sort) {
      case _FeedSort.newest:
        copy.sort((Job a, Job b) => b.createdAt.compareTo(a.createdAt));
      case _FeedSort.highest:
        copy.sort((Job a, Job b) =>
            (b.driverPayout ?? b.total).compareTo(a.driverPayout ?? a.total));
      case _FeedSort.pickupTime:
        copy.sort((Job a, Job b) {
          final DateTime? left = a.scheduledAt;
          final DateTime? right = b.scheduledAt;
          if (left == null && right == null) return 0;
          if (left == null) return -1;
          if (right == null) return 1;
          return left.compareTo(right);
        });
    }
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState jobs = ref.watch(driverJobsProvider);
    final bool available = ref.watch(driverProfileProvider).valueOrNull?.available ?? false;
    final List<Job> offers = _sorted(jobs.offered);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final Widget list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!jobs.loadedOnce && jobs.error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: LoadingView(),
          )
        else if (jobs.error != null && jobs.jobs.isEmpty)
          ErrorView(
            message: errorMessage(context, jobs.error!),
            onRetry: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
          )
        else if (offers.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: MovziEmptyState(
              icon: available ? Icons.hourglass_empty_rounded : Icons.power_settings_new_rounded,
              title: available ? l10n.homeNoRequests : l10n.homeOfflineTitle,
              body: available ? l10n.homeNoRequestsBody : l10n.homeOfflineBody,
            ),
          )
        else
          for (final Job job in offers)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: DriverRequestCard(
                job: job,
                arabic: l10n.isArabic,
                busy: _accepting == job.id,
                intakePaused: !available,
                onAccept: job.biddable ? () => _bid(job) : () => _accept(job),
                onDetails: () {},
              ),
            ),
        if (jobs.hasMore)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: TextButton(
              onPressed: jobs.loadingMore
                  ? null
                  : () => ref.read(driverJobsProvider.notifier).loadMore(),
              child: Text(l10n.seeAll),
            ),
          ),
      ],
    );

    final Widget body = RefreshIndicator(
      color: AppColors.deepGreen,
      onRefresh: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.navBarHeight + AppSpacing.md),
        children: <Widget>[
          const OfflineBanner(),
          MovziPageHeader(
            title: l10n.requestsTitle,
            subtitle: jobs.lastLoadedAt == null
                ? null
                : l10n.lastRefresh(
                    CairoDate.relative(jobs.lastLoadedAt!, arabic: l10n.isArabic)),
            iconAction: IconButton(
              onPressed: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
              tooltip: l10n.retry,
              icon: const Icon(Icons.refresh_rounded),
            ),
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                PopupMenuButton<_FeedSort>(
                  initialValue: _sort,
                  tooltip: l10n.sortLabel,
                  onSelected: (_FeedSort value) => setState(() => _sort = value),
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<_FeedSort>>[
                    PopupMenuItem<_FeedSort>(
                        value: _FeedSort.newest, child: Text(l10n.sortNewest)),
                    PopupMenuItem<_FeedSort>(
                        value: _FeedSort.highest, child: Text(l10n.sortHighest)),
                    PopupMenuItem<_FeedSort>(
                        value: _FeedSort.pickupTime, child: Text(l10n.sortPickupTime)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(AppSpacing.xs),
                    child: Icon(Icons.swap_vert_rounded),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: const DriverAvailabilityTile(compact: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: wide ? DashboardPage(main: list, side: const SizedBox.shrink()) : list,
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(bottom: false, child: WidePage(padding: EdgeInsets.zero, child: body)),
    );
  }
}
