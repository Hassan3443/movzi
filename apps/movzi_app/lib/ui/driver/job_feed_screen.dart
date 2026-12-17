import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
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
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import 'active_job_screen.dart';

/// The driver's feed: what is offered nearby, and the switch that decides
/// whether anything is offered at all.
///
/// Everything here is a large target. The accept button is the width of the
/// card and 64 tall, because it is pressed with a thumb while the driver is
/// standing next to a van, not sitting at a desk.
class JobFeedScreen extends ConsumerStatefulWidget {
  const JobFeedScreen({super.key});

  @override
  ConsumerState<JobFeedScreen> createState() => _JobFeedScreenState();
}

class _JobFeedScreenState extends ConsumerState<JobFeedScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    });
  }

  Future<void> _toggleAvailability(bool value) async {
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    final DriverProfile? profile = ref.read(driverProfileProvider).valueOrNull;
    final String? zoneId = profile?.zoneId ?? (zones.isEmpty ? null : zones.first.id);
    if (zoneId == null) {
      return;
    }
    await ref.read(driverProfileProvider.notifier).setAvailability(
          available: value,
          zoneId: zoneId,
        );
    if (value) {
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    }
  }

  Future<void> _accept(Job job) async {
    setState(() => _busy = true);
    final Job? accepted = await ref.read(jobDetailProvider(job.id).notifier).accept();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (accepted == null) {
      final String? reason = ref.read(jobDetailProvider(job.id).notifier).lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reason ?? AppLocalizations.of(context).errConflict)),
      );
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
      return;
    }
    ref.read(driverJobsProvider.notifier).replace(accepted);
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
    final TextEditingController amount = TextEditingController();
    final String? value = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.bidJob),
        content: TextField(
          controller: amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.bidAmount,
            hintText: l10n.bidAmountHint,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(amount.text),
            child: Text(l10n.bidSubmit),
          ),
        ],
      ),
    );
    amount.dispose();
    final int? parsed = int.tryParse((value ?? '').trim());
    if (parsed == null || parsed <= 0) {
      return;
    }
    final Job? updated = await ref.read(jobDetailProvider(job.id).notifier).bid(parsed);
    if (!mounted) {
      return;
    }
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.bidPlaced)),
      );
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
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () => ref.read(driverJobsProvider.notifier).refresh(status: 'requested'),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.xs,
            AppSpacing.driverScreen,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            const OfflineBanner(),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: available ? AppColors.deepGreen : AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(
                  color: available ? AppColors.deepGreen : AppColors.divider,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        available ? Icons.wifi_tethering_rounded : Icons.wifi_tethering_off_rounded,
                        color: available ? AppColors.lime : AppColors.inkMuted,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              available ? l10n.feedAvailable : l10n.feedUnavailable,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: available ? AppColors.onDark : AppColors.ink,
                              ),
                            ),
                            Text(
                              _zoneLabel(l10n, available, zone),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: available ? AppColors.onDarkMuted : AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: available,
                        activeColor: AppColors.lime,
                        onChanged: (bool value) => _toggleAvailability(value),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(l10n.offeredJobs, style: theme.textTheme.titleMedium),
                ),
                if (jobs.loading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(l10n.feedEmpty, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      available ? l10n.feedEmptyBody : l10n.feedUnavailableBody,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            else
              for (final Job job in offered)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: JobCard(
                    job: job,
                    arabic: l10n.isArabic,
                    showPayout: true,
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        PrimaryActionButton(
                          label: l10n.acceptJob,
                          icon: Icons.check_rounded,
                          busy: _busy,
                          height: AppSpacing.driverPrimaryTouch,
                          onPressed: _busy ? null : () => _accept(job),
                        ),
                        if (job.biddable) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => _bid(job),
                            icon: const Icon(Icons.gavel_rounded, size: 20),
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
            if (jobs.hasMore)
              OutlinedButton(
                onPressed: () => ref.read(driverJobsProvider.notifier).loadMore(),
                child: Text(l10n.seeAll),
              ),
          ],
        ),
      ),
    );
  }

  String _zoneLabel(AppLocalizations l10n, bool available, Zone? zone) {
    if (zone == null) {
      return available ? l10n.feedAvailableBody(l10n.feedZoneLabel) : l10n.feedUnavailableBody;
    }
    return available
        ? l10n.feedAvailableBody(zone.name)
        : l10n.feedUnavailableBody;
  }
}
