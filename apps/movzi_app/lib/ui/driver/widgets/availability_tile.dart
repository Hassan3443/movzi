import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../data/models/driver_profile.dart';
import '../../../data/models/zone.dart';
import '../../../data/state/driver_controller.dart';
import '../../../data/state/jobs_controller.dart';
import '../../../data/state/zones_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/section_card.dart';
import '../../shared/status_badge.dart';
import '../onboarding/kyc_screen.dart';

/// Whether this driver is taking work, in one place.
///
/// It used to live on the requests screen only, and the home screen had no way
/// to say it at all: a driver who had turned requests off saw an empty home and
/// had to guess why. Both screens now show this same tile, reading and writing
/// the same profile state, so the switch and the sentence above it cannot
/// disagree.
class DriverAvailabilityTile extends ConsumerStatefulWidget {
  const DriverAvailabilityTile({this.compact = false, super.key});

  /// The requests screen shows the state as one row; home shows the full card.
  final bool compact;

  @override
  ConsumerState<DriverAvailabilityTile> createState() => _DriverAvailabilityTileState();
}

class _DriverAvailabilityTileState extends ConsumerState<DriverAvailabilityTile> {
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final DriverProfile? profile = ref.read(driverProfileProvider).valueOrNull;
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    final String? zoneId = profile?.zoneId ?? (zones.isEmpty ? null : zones.first.id);
    if (zoneId == null) {
      // The zone list has not arrived; ask for it again rather than writing a
      // false state the server would refuse.
      ref.invalidate(zonesProvider);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.availabilityFailed)));
      return;
    }
    setState(() => _busy = true);
    final bool changed = await ref
        .read(driverProfileProvider.notifier)
        .setAvailability(available: value, zoneId: zoneId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!changed) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.availabilityFailed)));
      return;
    }
    if (value) {
      await ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<DriverProfile> async = ref.watch(driverProfileProvider);
    final DriverProfile? profile = async.valueOrNull;

    if (profile == null) {
      return SectionCard(
        padding: EdgeInsets.all(widget.compact ? AppSpacing.sm : AppSpacing.md),
        child: Row(children: <Widget>[
          const SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: AppSpacing.sm),
          Text(l10n.loading, style: text.bodySmall),
        ]),
      );
    }

    // A driver whose papers are not approved cannot be made available, and the
    // switch would only fail. The tile says what is missing and where to fix it.
    if (!profile.canTakeJobs) {
      final bool rejected = profile.kycStatus == KycStatus.rejected;
      return SectionCard(
        title: rejected ? l10n.kycRejectedTitle : l10n.kycPendingTitle,
        padding: EdgeInsets.all(widget.compact ? AppSpacing.sm : AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              rejected
                  ? (profile.kycReason ?? l10n.kycRejectedBody)
                  : l10n.kycPendingBody,
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => KycScreen(profile: profile)),
                ),
                icon: const Icon(Icons.badge_outlined),
                label: Text(l10n.editPapers),
              ),
            ),
          ],
        ),
      );
    }

    final bool available = profile.available;
    final String title = available ? l10n.availabilityAvailableTitle : l10n.availabilityPausedTitle;
    final String body = available ? l10n.availabilityAvailableBody : l10n.availabilityPausedBody;
    final Zone? zone = ref.watch(driverZoneProvider);

    final Widget control = Switch(
      value: available,
      onChanged: _busy ? null : _toggle,
      // Off is a state, not a broken control: a visible outline track with a
      // white thumb reads as "you can turn this on", where Material's default
      // grey looked like something the app had disabled (Hassan, section 13).
      activeThumbColor: AppColors.surface,
      activeTrackColor: AppColors.success,
      inactiveThumbColor: AppColors.surface,
      inactiveTrackColor: AppColors.outline,
    );

    if (widget.compact) {
      return SectionCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            Icon(
              available ? Icons.bolt_rounded : Icons.pause_circle_outline_rounded,
              color: available ? AppColors.success : AppColors.inkMuted,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(l10n.requestsAvailability,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            ),
            StatusBadge(
              label: available ? l10n.requestsEnabled : l10n.requestsDisabled,
              tone: available ? StatusTone.success : StatusTone.neutral,
              dense: true,
            ),
            control,
          ],
        ),
      );
    }

    // One control: the row toggles, the switch mirrors it, and the word beside
    // the title says the state. It used to carry a title, a sentence explaining
    // the switch, and a second card below with the same sentence and a button
    // that did the same thing (Hassan, section 15).
    return SectionCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      highlighted: available,
      onTap: _busy ? null : () => _toggle(!available),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: available ? AppColors.successTint : AppColors.greenTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(
              available ? Icons.bolt_rounded : Icons.pause_circle_outline_rounded,
              color: available ? AppColors.success : AppColors.inkMuted,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.requestsAvailability,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                // The state is a word under the label, not a badge competing
                // with the switch for the row: the label wrapped in two.
                Text(available ? l10n.requestsEnabled : l10n.requestsDisabled,
                    style: text.bodySmall?.copyWith(
                        color: available ? AppColors.success : AppColors.inkMuted,
                        fontWeight: FontWeight.w600)),
                // The one fact worth a line: where he is visible right now.
                if (available && zone != null) ...<Widget>[
                  Text(l10n.feedAvailableBody(zone.displayName(l10n.isArabic)),
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          control,
        ],
      ),
    );
  }
}
