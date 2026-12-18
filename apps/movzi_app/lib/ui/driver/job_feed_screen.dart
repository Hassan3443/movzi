import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/driver_profile.dart';
import '../../data/models/job.dart';
import '../../data/models/zone.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/zones_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/account_screen.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/wide_page.dart';
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import 'active_job_screen.dart';

/// The driver's feed: what is offered nearby, and the switch that decides
/// whether anything is offered at all.
///
/// Everything here is a large target. The accept button is the width of the
/// card and 64 tall, because it is pressed with a thumb while the driver is
/// Marks where the wide feed splits into its two columns. Renders nothing.
class _FeedSplit extends StatelessWidget {
  const _FeedSplit();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// standing next to a van, not sitting at a desk.
class JobFeedScreen extends ConsumerStatefulWidget {
  const JobFeedScreen({super.key});

  @override
  ConsumerState<JobFeedScreen> createState() => _JobFeedScreenState();
}

class _JobFeedScreenState extends ConsumerState<JobFeedScreen> {
  String? _accepting;
  bool _switching = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    });
    // The list refreshes itself while a driver is on it. Pulling down is a
    // gesture nobody makes while standing next to a van with gloves on, and a
    // feed that only moves when touched looks dead.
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

  Future<void> _toggleAvailability(bool value) async {
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    final DriverProfile? profile = ref.read(driverProfileProvider).valueOrNull;
    final String? zoneId = profile?.zoneId ?? (zones.isEmpty ? null : zones.first.id);
    if (_switching) return;
    if (zoneId == null) {
      ref.invalidate(zonesProvider);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).availabilityFailed)));
      return;
    }
    setState(() => _switching = true);
    final bool changed = await ref.read(driverProfileProvider.notifier).setAvailability(
          available: value,
          zoneId: zoneId,
        );
    if (!mounted) return;
    setState(() => _switching = false);
    if (!changed) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).availabilityFailed)));
      return;
    }
    if (value) {
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    }
  }

  Future<void> _accept(Job job) async {
    setState(() => _accepting = job.id);
    final Job? accepted = await ref.read(jobDetailProvider(job.id).notifier).accept();
    if (!mounted) {
      return;
    }
    setState(() => _accepting = null);
    if (accepted == null) {
      final reason = ref.read(jobDetailProvider(job.id).notifier).lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(reason == null
                ? AppLocalizations.of(context).errConflict
                : errorMessage(context, reason))),
      );
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
      return;
    }
    ref.read(driverJobsProvider.notifier).replace(accepted);
    ref.read(activeJobsProvider.notifier).replace(accepted);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ActiveJobScreen(jobId: accepted.id),
      ),
    );
    if (mounted) {
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    }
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
          builder: (context, update) => PopScope(
              canPop: !busy,
              child: AlertDialog(
                scrollable: true,
                title: Text(l10n.bidJob),
                content: TextField(
                  enabled: !busy,
                  autofocus: true,
                  textDirection: TextDirection.ltr,
                  onChanged: (value) => amount = value,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: l10n.bidAmount, hintText: l10n.bidAmountHint, errorText: error),
                ),
                actions: [
                  TextButton(
                      onPressed: busy ? null : () => Navigator.pop(dialog),
                      child: Text(l10n.cancel)),
                  PrimaryActionButton(
                      label: l10n.bidSubmit,
                      busy: busy,
                      onPressed: () async {
                        final parsed = int.tryParse(amount.trim());
                        if (parsed == null || parsed <= 0) {
                          update(() => error = l10n.bidInvalid);
                          announceError(context, l10n.bidInvalid);
                          return;
                        }
                        update(() {
                          busy = true;
                          error = null;
                        });
                        final updated =
                            await ref.read(jobDetailProvider(job.id).notifier).bid(parsed);
                        if (!dialog.mounted) return;
                        if (updated == null) {
                          update(() {
                            busy = false;
                            error = l10n.bidFailed;
                            announceError(context, l10n.bidFailed);
                          });
                        } else {
                          Navigator.pop(dialog, true);
                        }
                      }),
                ],
              ))),
    );
    if (mounted && sent == true) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.bidPlaced)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<DriverProfile> profileAsync = ref.watch(driverProfileProvider);
    final DriverProfile? profile = profileAsync.valueOrNull;
    final JobListState jobs = ref.watch(driverJobsProvider);
    final Zone? zone = ref.watch(driverZoneProvider);
    final List<Job> offered = jobs.offered;
    final bool available = profile?.available ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.feedTitle),
        actions: <Widget>[
          IconButton(
            onPressed: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
          // Three tabs, as the plan asks: the account lives in the header, not in the bar.
          IconButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(builder: (_) => const AccountScreen(isDriver: true)),
            ),
            icon: const Icon(Icons.person_outline_rounded),
            tooltip: l10n.accountTitle,
          ),
        ],
      ),
      body: LayoutBuilder(builder: (BuildContext context, BoxConstraints page) {
        // Wide: whether you are taking work and which zone you are in is a
        // standing state, so it sits in its own column beside the offers
        // instead of stacking above them and pushing them down the page.
        final bool wide = page.maxWidth >= AppBreakpoints.wide;
        final List<Widget> blocks = <Widget>[
            const OfflineBanner(),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                // Availability is a state, not an announcement: a tinted surface keeps
                // the list of available moves as the loudest thing on the screen.
                color: available ? AppColors.greenTint : AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(
                  color: available ? AppColors.greenMid : AppColors.divider,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        available ? Icons.wifi_tethering_rounded : Icons.wifi_tethering_off_rounded,
                        color: available ? AppColors.deepGreen : AppColors.inkMuted,
                        size: AppSpacing.iconLg,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              available ? l10n.feedAvailable : l10n.feedUnavailable,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              _zoneLabel(l10n, available, zone),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // On is a solid brand-green track with a light knob, off is a
                      // grey track: a dark knob on a sage track is the inverse of
                      // every switch a driver has ever used, and it read as a
                      // decorative pill rather than a live control. Material mirrors
                      // the whole switch in RTL on its own.
                      Switch.adaptive(
                        value: available,
                        activeTrackColor: AppColors.deepGreen,
                        activeThumbColor: AppColors.offWhite,
                        inactiveTrackColor: AppColors.divider,
                        inactiveThumbColor: AppColors.surface,
                        onChanged: _switching ? null : _toggleAvailability,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const _FeedSplit(),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(l10n.offeredJobs, style: theme.textTheme.titleMedium),
                ),
                if (jobs.lastLoadedAt != null)
                  Text(
                    l10n.lastUpdate(
                        CairoDate.relative(jobs.lastLoadedAt!, arabic: l10n.isArabic)),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                if (jobs.loading)
                  const SizedBox(
                    width: AppSpacing.md,
                    height: AppSpacing.md,
                    child: Center(child: LinearProgressIndicator()),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (jobs.error != null && jobs.jobs.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.sync_problem_rounded),
                title: Text(errorMessage(context, jobs.error!)),
                trailing: IconButton(
                  tooltip: l10n.retry,
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => ref.read(driverJobsProvider.notifier).refresh(),
                ),
              ),
            if (jobs.error != null && jobs.jobs.isEmpty)
              ErrorView(
                message: errorMessage(context, jobs.error!),
                onRetry: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
              )
            else if (jobs.loading && !jobs.loadedOnce)
              const LoadingView()
            else if (offered.isEmpty)
              SectionCard(
                  child: EmptyView(
                icon: available ? Icons.local_shipping_outlined : Icons.wifi_tethering_off_rounded,
                // The header above already says the intake is paused; saying it
                // twice on one screen made the second one read as a second
                // problem. Offline, this empty state says what it means for him:
                // no moves are coming through.
                title: available ? l10n.feedEmpty : l10n.feedOfflineTitle,
                body: available ? l10n.feedEmptyBody : l10n.feedUnavailableBody,
                action: TextButton(
                    onPressed: _switching
                        ? null
                        : () => available
                            ? ref.read(driverJobsProvider.notifier).refresh(status: 'requested')
                            : _toggleAvailability(true),
                    child: Text(available ? l10n.retry : l10n.goOnline)),
              ))
            else
              for (final Job job in offered)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: JobCard(
                    job: job,
                    arabic: l10n.isArabic,
                    showPayout: true,
                    intakePaused: !available,
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        PrimaryActionButton(
                          label: l10n.acceptJob,
                          icon: Icons.check_rounded,
                          busy: _accepting == job.id,
                          height: AppSpacing.driverPrimaryTouch,
                          onPressed: _accepting != null ? null : () => _accept(job),
                        ),
                        if (job.biddable) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          OutlinedButton.icon(
                            onPressed: _accepting != null ? null : () => _bid(job),
                            icon: const Icon(Icons.gavel_rounded, size: AppSpacing.iconMd),
                            label: Text(l10n.bidJob),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(AppSpacing.driverTouch),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            if (jobs.loadingMore)
              const LoadingView()
            else if (jobs.hasMore)
              OutlinedButton(
                onPressed: () => ref.read(driverJobsProvider.notifier).loadMore(),
                child: Text(l10n.moreOffers),
              ),
        ];
        final int split = blocks.indexWhere((Widget w) => w is _FeedSplit);
        final List<Widget> top = split < 0 ? blocks : blocks.sublist(0, split);
        final List<Widget> list = split < 0
            ? const <Widget>[]
            : blocks.sublist(split + 1).where((Widget w) => w is! _FeedSplit).toList();
        const EdgeInsets pad = EdgeInsets.fromLTRB(
          AppSpacing.driverScreen,
          AppSpacing.xs,
          AppSpacing.driverScreen,
          AppSpacing.xxl,
        );
        if (!wide) {
          return RefreshIndicator(
            color: AppColors.deepGreen,
            onRefresh: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pad,
              children: <Widget>[...top, ...list],
            ),
          );
        }
        return WidePage(
          padding: EdgeInsets.zero,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: AppWide.listPane,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md, AppSpacing.xs, 0, AppSpacing.xxl),
                  children: top,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                      0, AppSpacing.xs, AppSpacing.md, AppSpacing.xxl),
                  children: list,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  String _zoneLabel(AppLocalizations l10n, bool available, Zone? zone) {
    if (zone == null) {
      return available ? l10n.feedAvailableBody(l10n.feedZoneLabel) : l10n.feedUnavailableBody;
    }
    return available
        ? l10n.feedAvailableBody(zone.displayName(l10n.isArabic))
        : l10n.feedUnavailableBody;
  }
}
