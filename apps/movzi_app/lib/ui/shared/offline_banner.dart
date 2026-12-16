import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/sync_controller.dart';
import '../../data/state/sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../driver/pod_screen.dart';

/// Shown above the driver's content whenever something is waiting for a
/// network, or when the API refused something outright. It never blocks the
/// screen: the driver keeps working, the banner just tells them nothing is
/// lost.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SyncState sync = ref.watch(syncProvider);
    final SyncOutcome? last = sync.lastOutcome;
    final int failed = last?.failed ?? 0;

    // A refusal outranks the waiting count: it is the one case that needs the
    // driver to do something rather than wait.
    if (failed > 0) {
      final List<String> proofs = last?.failedProofJobIds ?? const <String>[];
      return _Banner(
        icon: Icons.error_outline_rounded,
        color: AppColors.danger,
        tint: AppColors.dangerTint,
        body: Text(
          l10n.syncFailed('$failed'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        action: proofs.isEmpty
            ? null
            : TextButton(
                onPressed: () => _reopenProof(context, ref, proofs.first),
                child: Text(l10n.syncFailedAction),
              ),
      );
    }

    if (!sync.hasPending && !sync.syncing) {
      return const SizedBox.shrink();
    }

    return _Banner(
      icon: Icons.cloud_off_rounded,
      color: AppColors.warning,
      tint: AppColors.warningTint,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            l10n.offlineTitle,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.warning,
                ),
          ),
          Text(
            sync.syncing ? l10n.syncing : l10n.pendingSync('${sync.pending}'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      action: TextButton(
        onPressed: sync.syncing ? null : () => ref.read(syncProvider.notifier).flush(),
        child: Text(l10n.podRetrySync),
      ),
    );
  }

  /// The proof was refused, so the way forward is to capture it again on the
  /// job it belongs to. The notice clears once the driver has been sent there:
  /// repeating it would only nag a driver who has already seen it.
  Future<void> _reopenProof(BuildContext context, WidgetRef ref, String jobId) async {
    ref.read(syncProvider.notifier).acknowledgeFailures();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => PodScreen(jobId: jobId)),
    );
    ref.invalidate(jobDetailProvider(jobId));
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.tint,
    required this.body,
    this.action,
  });

  final IconData icon;
  final Color color;
  final Color tint;
  final Widget body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: color, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 22),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: body),
          if (action != null) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            action!,
          ],
        ],
      ),
    );
  }
}
