import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/nav/nav_launcher.dart';

import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/money_format.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/job.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/job_status_labels.dart';
import '../../shared/money_text.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/zone_label.dart';
import '../../shared/photo_picker.dart';
import '../../shared/section_card.dart';
import '../../shared/status_badge.dart';

/// The stage the move is in, in one compact row: what happened, and what the
/// driver does next. The screen used to spend a third of its height on a
/// banner that said the same sentence twice.
class DriverStageHeader extends StatelessWidget {
  const DriverStageHeader({required this.job, this.nextStep, super.key});

  final Job job;
  final String? nextStep;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final StatusTone tone = switch (job.status) {
      JobStatus.delivered || JobStatus.completed => StatusTone.success,
      JobStatus.disputed || JobStatus.cancelled => StatusTone.danger,
      JobStatus.atPickup || JobStatus.atDropoff => StatusTone.pending,
      _ => StatusTone.progress,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: StatusBadge.fill(tone),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
          child: Icon(jobStatusIcon(job.status), color: StatusBadge.ink(tone)),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                jobStatusLabel(l10n, job.status, asDriver: true),
                style: text.titleLarge?.copyWith(
                  color: StatusBadge.ink(tone),
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (nextStep != null && nextStep!.trim().isNotEmpty)
                Text('${l10n.isArabic ? "الخطوة الجاية" : "Next"} · $nextStep',
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}

/// Where the driver is going now. First thing under the header, because it is
/// the only fact that decides the next hour of their day.
class DriverDestinationCard extends StatelessWidget {
  const DriverDestinationCard({required this.job, required this.arabic, super.key});

  final Job job;
  final bool arabic;

  bool get _toPickup => job.status == JobStatus.assigned ||
      job.status == JobStatus.enRoutePickup ||
      job.status == JobStatus.atPickup;

  String _place(AppLocalizations l10n) {
    final String zone = _toPickup ? job.pickupLabel(arabic, '') : job.dropoffLabel(arabic, '');
    if (zone.trim().isNotEmpty) return zone;
    return _toPickup ? l10n.pickupUnavailable : l10n.dropoffUnavailable;
  }

  String? get _address {
    final String? address = (_toPickup ? job.pickupAddress : job.dropoffAddress)?.trim();
    return (address == null || address.isEmpty) ? null : address;
  }

  Future<void> _openMaps(BuildContext context) async {
    final double? lat = _toPickup ? job.pickupLat : job.dropoffLat;
    final double? lng = _toPickup ? job.pickupLng : job.dropoffLng;
    final String? address = _address;
    // A phone with no maps app is not a crash: the button says it could not
    // open rather than doing nothing. Which app it tries is the driver's own
    // choice, read here so a change in settings applies to the next tap.
    final bool opened = await openNavigation(
      lat: lat,
      lng: lng,
      address: address,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).mapMissing)),
      );
    }
  }

  Future<void> _copy(BuildContext context) async {
    final String text = [_place(AppLocalizations.of(context)), if (_address != null) _address!].join(' - ');
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).addressCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                _toPickup ? Icons.trip_origin_rounded : Icons.place_rounded,
                size: 18,
                color: AppColors.deepGreen,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(l10n.nextDestination,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelMedium?.copyWith(color: AppColors.inkMuted)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(_place(l10n),
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          if (_address != null)
            Text(_address!,
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
                maxLines: 3,
                overflow: TextOverflow.ellipsis),
          if (job.scheduledAt != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              l10n.scheduledFor(CairoDate.dayOrDate(job.scheduledAt!, arabic: l10n.isArabic)),
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: PrimaryActionButton(
                  label: l10n.openInMaps,
                  icon: Icons.near_me_rounded,
                  tone: ActionTone.primary,
                  onPressed: () => _openMaps(context),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton.filledTonal(
                onPressed: () => _copy(context),
                tooltip: l10n.copyAddress,
                icon: const Icon(Icons.copy_rounded),
                style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
              ),
            ],
          ),
        ],
      ),
    );
  }

}

/// The contact for the leg the driver is on: the sender on the way to the load,
/// the receiver on the way to the drop-off.
class DriverContactTile extends StatelessWidget {
  const DriverContactTile({required this.job, required this.arabic, super.key});

  final Job job;
  final bool arabic;

  bool get _toPickup => job.status == JobStatus.assigned ||
      job.status == JobStatus.enRoutePickup ||
      job.status == JobStatus.atPickup;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String? name = _toPickup ? job.shipperName : job.receiverName;
    final String? phone = _toPickup ? job.shipperPhone : job.receiverPhone;
    final String role = _toPickup ? l10n.contactSender : l10n.contactReceiver;

    if (phone == null || phone.trim().isEmpty) {
      return SectionCard(
        child: Row(
          children: <Widget>[
            const Icon(Icons.person_outline_rounded, color: AppColors.inkMuted),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(l10n.contactUnavailable,
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
            ),
          ],
        ),
      );
    }

    return SectionCard(
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppColors.greenTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_rounded, color: AppColors.deepGreen),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(name == null || name.trim().isEmpty ? role : name,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(role, style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
            tooltip: l10n.callContact,
            icon: const Icon(Icons.call_rounded),
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
          ),
          const SizedBox(width: AppSpacing.xxs),
          IconButton.filledTonal(
            onPressed: () => launchUrl(
              Uri.parse('https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}'),
              mode: LaunchMode.externalApplication,
            ),
            tooltip: l10n.whatsappContact,
            icon: const Icon(Icons.chat_rounded),
            style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
          ),
        ],
      ),
    );
  }
}

/// What to collect, and what the driver keeps. Two different numbers, and the
/// screen says which is which: the amount at the door is the customer's price,
/// the earnings are what lands after the platform's commission.
class DriverCashCard extends StatelessWidget {
  const DriverCashCard({
    required this.job,
    required this.arabic,
    this.onCollect,
    this.onProblem,
    this.busy = false,
    super.key,
  });

  final Job job;
  final bool arabic;

  /// Recording the collection, and reporting what went wrong instead. Both are
  /// null once there is nothing left to record, so the buttons never sit on a
  /// screen where the answer is already known.
  final VoidCallback? onCollect;
  final VoidCallback? onProblem;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool cod = job.isCashOnDelivery;
    final bool delivered = job.status == JobStatus.delivered || job.status == JobStatus.completed;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(cod ? Icons.payments_outlined : Icons.verified_outlined,
                  size: 18, color: cod ? AppColors.warning : AppColors.success),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  cod
                      ? (delivered ? l10n.collectCashCollected : l10n.cashToCollect)
                      : l10n.collectPrepaidTitle,
                  style: text.labelMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          // The amount on its own line: beside its hint at this size the two
          // fight for the width and the currency mark ends up on a line of its
          // own, under the number.
          if (cod)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                MoneyText(
                  job.total,
                  arabic: arabic,
                  style: text.displaySmall?.copyWith(color: AppColors.deepGreen),
                ),
                Text(l10n.cashCodHint,
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ],
            )
          else
            Text(l10n.collectPrepaidBody,
                style: text.bodyMedium?.copyWith(color: AppColors.success)),
          if (job.driverPayout != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            DetailRow(label: l10n.yourEarnings, value: MoneyFormat.egp(job.driverPayout!, arabic: arabic)),
            if (job.commission != null)
              DetailRow(
                label: l10n.platformCommission,
                value: MoneyFormat.signedEgp(-job.commission!.abs(), arabic: arabic),
              ),
          ],
          // What he said at the door, once he has said it. A delivery no longer
          // closes on the assumption that cash changed hands, so the card shows
          // which of the two facts is on record.
          if (cod && job.cash != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            _CashRecorded(cash: job.cash!, arabic: arabic),
          ],
          if (cod && job.cash == null && onCollect != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.cashCollectPrompt,
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xs),
            FilledButton.icon(
              onPressed: busy ? null : onCollect,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text(l10n.cashCollectedAction),
            ),
            const SizedBox(height: AppSpacing.xxs),
            OutlinedButton.icon(
              onPressed: busy ? null : onProblem,
              icon: const Icon(Icons.report_gmailerrorred_outlined, size: 18),
              label: Text(l10n.cashProblemAction),
            ),
          ],
        ],
      ),
    );
  }
}

/// The cargo photos: a compact grid, the counter in words, and the two ways to
/// add one. Uploading stays in the screen's hands - this only draws the state.
class CargoPhotoGrid extends StatelessWidget {
  const CargoPhotoGrid({
    required this.photos,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onRemove,
    this.busy = false,
    this.uploaded = false,
    this.savedOnDevice = false,
    this.title,
    this.hint,
    super.key,
  });

  final List<String> photos;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final ValueChanged<String> onRemove;
  final bool busy;
  final bool uploaded;
  final bool savedOnDevice;
  final String? title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool full = photos.length >= AppLimits.photos;
    return SectionCard(
      title: title ?? l10n.cargoPhotosTitle,
      trailing: Text(
        l10n.cargoPhotosCount('${photos.length}', '${AppLimits.photos}'),
        style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(hint ?? l10n.cargoPhotosHint,
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final String path in photos)
                PhotoTile(path: path, size: 76, onRemove: () => onRemove(path)),
              if (!full)
                AddPhotoTile(
                  size: 76,
                  label: l10n.addPhoto,
                  icon: Icons.photo_camera_rounded,
                  onTap: onAddCamera,
                ),
              if (!full)
                AddPhotoTile(
                  size: 76,
                  label: l10n.galleryShort,
                  icon: Icons.photo_library_rounded,
                  filled: false,
                  onTap: onAddGallery,
                ),
            ],
          ),
          if (photos.length == 1)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(l10n.cargoPhotosRecommended,
                  style: text.labelSmall?.copyWith(color: AppColors.warning)),
            ),
          if (uploaded)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(children: <Widget>[
                const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.success),
                const SizedBox(width: AppSpacing.xxs),
                Text(l10n.photoUploaded,
                    style: text.labelSmall?.copyWith(color: AppColors.success)),
              ]),
            ),
          if (savedOnDevice)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(children: <Widget>[
                const Icon(Icons.cloud_off_rounded, size: 16, color: AppColors.warning),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: Text(l10n.conditionQueued,
                      style: text.labelSmall?.copyWith(color: AppColors.warning)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}


/// The collection as recorded: the amount taken, or the exception the driver
/// reported and what is still outstanding.
class _CashRecorded extends StatelessWidget {
  const _CashRecorded({required this.cash, required this.arabic});

  final JobCash cash;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool ok = cash.isCollected;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: ok
            ? AppColors.success.withValues(alpha: 0.08)
            : AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(ok ? Icons.verified_rounded : Icons.error_outline_rounded,
                  size: 18, color: ok ? AppColors.success : AppColors.warning),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  ok ? l10n.cashRecordedCollected : l10n.cashRecordedProblem,
                  style: text.labelLarge?.copyWith(
                    color: ok ? AppColors.success : AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          if (ok)
            DetailRow(
              label: l10n.cashCollectedLabel,
              value: MoneyFormat.egp(cash.collectedAmount ?? cash.amount, arabic: arabic),
            )
          else ...<Widget>[
            if (cash.collectedAmount != null)
              DetailRow(
                label: l10n.cashCollectedLabel,
                value: MoneyFormat.egp(cash.collectedAmount!, arabic: arabic),
              ),
            DetailRow(
              label: l10n.cashOutstandingLabel,
              value: MoneyFormat.egp(cash.outstanding, arabic: arabic),
            ),
            if (cash.note != null && cash.note!.trim().isNotEmpty)
              Text(cash.note!, style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
            Text(l10n.cashProblemOpsNote,
                style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ],
        ],
      ),
    );
  }
}
