import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_client.dart';
import '../../data/models/job.dart';
import '../../data/models/proof.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/delivery_evidence_gallery.dart';
import '../shared/job_card.dart';
import '../shared/policy_screens.dart';
import '../shared/primary_action_button.dart';
import '../shared/responsive_sheet.dart';
import '../shared/section_card.dart';
import '../shared/wide_page.dart';
import 'dispute_dialog.dart';
import 'rating_screen.dart';
import 'rebook.dart';

/// The customer's side of the proof of delivery: what the driver recorded, the
/// evidence behind it, and the one decision left - did the goods arrive.
///
/// The screen is built around that single decision. Everything above it is
/// material to check it against; everything below it is the two answers, of
/// equal weight, sitting where a thumb reaches them.
class DeliveryConfirmationScreen extends ConsumerStatefulWidget {
  const DeliveryConfirmationScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<DeliveryConfirmationScreen> createState() =>
      _DeliveryConfirmationScreenState();
}

class _DeliveryConfirmationScreenState
    extends ConsumerState<DeliveryConfirmationScreen> {
  bool _busy = false;

  /// A last look before the move closes, then the one call that records the
  /// customer's own word that it arrived. Until this existed the button opened a
  /// dialog and pushed the rating screen: the driver was the only party on
  /// record, and tapping confirm changed nothing anywhere.
  Future<void> _confirmReceipt(AppLocalizations l10n) async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _ConfirmDialog(l10n: l10n),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(jobRepositoryProvider).confirmReceipt(widget.jobId);
      ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
            builder: (_) => RatingScreen(jobId: widget.jobId)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.confirmReceiptFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Files the dispute, then shows it on this screen: a report the reporter
  /// cannot see is a report he does not believe was sent.
  Future<void> _reportProblem(AppLocalizations l10n) async {
    // A sheet on a phone, a centred dialog on a wide window: the form is long
    // enough that an alert would scroll its own submit button out of reach.
    final Job? job = await showSheet<Job>(
      context,
      showDragHandle: true,
      builder: (BuildContext context) => DisputeDialog(jobId: widget.jobId),
    );
    if (job == null || !mounted) return;
    ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.disputeSent)));
  }

  Future<void> _copyReference(AppLocalizations l10n) async {
    await Clipboard.setData(ClipboardData(text: widget.jobId));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.referenceCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));
    // Proof photos live behind the API's auth: absolute URL plus the bearer token.
    final ApiClient api = ref.watch(apiClientProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.deliveryConfirmHeader)),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () =>
            ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) {
          final JobProof? proof = job.proof;
          final bool disputed = job.dispute != null;
          final bool confirmed = job.shipperConfirmedAt != null;
          return Column(
            children: <Widget>[
              Expanded(
                // One record on a desk-sized window: the proof, the money and the
                // confirmation read as a column, not as a strip stretched across
                // 1600 points. The phone never sees the difference.
                child: WidePage(
                  maxWidth: AppWide.accountPage,
                  padding: EdgeInsets.zero,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.sm,
                      AppSpacing.screen,
                      AppSpacing.md,
                    ),
                    children: <Widget>[
                      _ReferenceRow(
                        jobId: job.id,
                        onCopy: () => _copyReference(l10n),
                        l10n: l10n,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _StatusPanel(
                          job: job, proof: proof, confirmed: confirmed),
                      if (proof?.otpVerified == true) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child:
                              _VerifiedBadge(label: l10n.deliveryVerifiedBadge),
                        ),
                      ],
                      if (disputed) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        SectionCard(
                          title: job.dispute!.isOpen
                              ? l10n.disputeBanner
                              : l10n.disputeResolvedLabel,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(job.dispute!.reason,
                                  style: theme.textTheme.bodyMedium,
                                  textDirection: TextDirection.rtl),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                job.dispute!.isOpen
                                    ? l10n.disputeUnderReview
                                    : (job.dispute!.note ??
                                        l10n.disputeResolvedLabel),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (proof != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        DeliveryEvidenceGallery(
                          title: l10n.proofPhotos,
                          urls: proof.photoUrls,
                          resolve: api.resolveMediaUrl,
                          semanticLabel: l10n.proofPhotos,
                          waivedNote: proof.photosWaived
                              ? _WaivedNote(proof: proof, l10n: l10n)
                              : null,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      _DetailsSection(job: job, proof: proof, l10n: l10n),
                      const SizedBox(height: AppSpacing.md),
                      // What a finished move leaves the customer with, kept quiet
                      // under the decision: the receipt the server issues, the same
                      // route booked again, and the complaint once there is one.
                      if (job.receiptToken != null)
                        OutlinedButton.icon(
                          onPressed: () => launchUrl(
                            Uri.parse(
                                '${Env.webBaseUrl}/receipt/${job.receiptToken}'),
                            mode: LaunchMode.externalApplication,
                          ),
                          icon: const Icon(Icons.receipt_long_outlined,
                              size: AppSpacing.iconMd),
                          label: Text(l10n.receiptOpen),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => rebookJob(context, ref, job),
                        icon: const Icon(Icons.refresh_rounded,
                            size: AppSpacing.iconMd),
                        label: Text(l10n.rebookAction),
                      ),
                      if (disputed)
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                                builder: (_) => const ComplaintsScreen()),
                          ),
                          icon: const Icon(Icons.report_gmailerrorred_rounded,
                              size: AppSpacing.iconMd),
                          label: Text(l10n.disputeFollowUp),
                        ),
                    ],
                  ),
                ),
              ),
              _BottomActions(
                l10n: l10n,
                busy: _busy,
                confirmed: confirmed,
                disputed: disputed,
                onConfirm: () => _confirmReceipt(l10n),
                onReport: () => _reportProblem(l10n),
                onRate: () => Navigator.of(context).pushReplacement<void, void>(
                  MaterialPageRoute<void>(
                      builder: (_) => RatingScreen(jobId: job.id)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// «نقلة #MVZ-2402» with a copy action. The reference is the thing a customer
/// quotes to support, so it is one tap from the clipboard instead of a
/// transcription exercise.
class _ReferenceRow extends StatelessWidget {
  const _ReferenceRow(
      {required this.jobId, required this.onCopy, required this.l10n});

  final String jobId;
  final VoidCallback onCopy;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Text(
          l10n.moveRefLabel,
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(width: AppSpacing.xs),
        MoveRef(id: jobId),
        // The copy action belongs beside the reference it copies. Pushed to the
        // far edge by a Spacer, it floated alone on a desk-sized window, a
        // clipboard icon with nothing next to it.
        IconButton(
          onPressed: onCopy,
          tooltip: l10n.copyReference,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.copy_rounded,
              size: AppSpacing.iconMd, color: AppColors.inkMuted),
        ),
      ],
    );
  }
}

/// The driver's report, not the customer's confirmation. Soft, informative, and
/// deliberately not the green success block: that belongs to the state after
/// this one, and showing it early told a customer the move was finished while a
/// confirm button sat underneath.
class _StatusPanel extends StatelessWidget {
  const _StatusPanel(
      {required this.job, required this.proof, required this.confirmed});

  final Job job;
  final JobProof? proof;
  final bool confirmed;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool disputed = job.dispute != null;
    final (IconData icon, Color fill, Color ink, String title, String body) =
        disputed
            ? (
                Icons.report_problem_rounded,
                AppColors.dangerTint,
                AppColors.danger,
                l10n.deliveryDisputedState,
                l10n.deliveryDisputedBody,
              )
            : confirmed
                ? (
                    Icons.verified_rounded,
                    AppColors.successTint,
                    AppColors.success,
                    l10n.receiptConfirmedTitle,
                    l10n.receiptConfirmedBody,
                  )
                : (
                    Icons.inventory_2_outlined,
                    // Waiting on the customer: amber, the same colour the
                    // tracker uses for this state.
                    AppColors.warningTint,
                    AppColors.deepGreen,
                    l10n.statusDriverRecorded,
                    proof?.photosWaived == true
                        ? l10n.deliveryConfirmBodyWaived
                        : l10n.deliveryConfirmBody,
                  );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: ink, size: AppSpacing.iconLg),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title,
                    style: theme.textTheme.titleMedium?.copyWith(color: ink)),
                const SizedBox(height: AppSpacing.xxs),
                Text(body,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerifiedBadge extends StatelessWidget {
  const _VerifiedBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.greenTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.check_circle_outline_rounded,
              size: AppSpacing.iconSm, color: AppColors.deepGreen),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.deepGreen,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _WaivedNote extends StatelessWidget {
  const _WaivedNote({required this.proof, required this.l10n});

  final JobProof proof;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.proofPhotosWaived, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.micro),
          Text(
            switch (proof.photosWaivedReason) {
              'permission_denied' => l10n.proofWaivedPermission,
              'capture_failed' => l10n.proofWaivedCaptureFailed,
              _ => l10n.proofWaivedNoCamera,
            },
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.micro),
          Text(l10n.proofWaivedNote, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// What was delivered, when, by whom, for how much. Compact rows with an icon
/// each: a customer checking a receipt reads down the left edge, not through
/// paragraphs.
class _DetailsSection extends StatelessWidget {
  const _DetailsSection(
      {required this.job, required this.proof, required this.l10n});

  final Job job;
  final JobProof? proof;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final String? destination = job.dropoffAddress ?? job.dropoffZoneName;
    final JobProof? evidence = proof;
    return SectionCard(
      title: l10n.summaryTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (job.driverName != null)
            _DetailLine(
              icon: Icons.person_outline_rounded,
              label: l10n.driverLabel,
              value: job.driverName!,
            ),
          if (evidence != null)
            _DetailLine(
              icon: Icons.schedule_rounded,
              label: l10n.deliveryTimeLabel,
              value: CairoDate.dateTime(evidence.capturedAt,
                  arabic: l10n.isArabic),
            ),
          if (destination != null && destination.trim().isNotEmpty)
            _DetailLine(
              icon: Icons.place_outlined,
              label: l10n.deliveryDestinationLabel,
              value: destination,
            ),
          _DetailLine(
            icon: Icons.payments_outlined,
            label: l10n.paymentMethod,
            value: job.isCashOnDelivery ? l10n.payCash : l10n.payOnline,
          ),
          _DetailLine(
            icon: Icons.receipt_long_outlined,
            label: l10n.paymentStatusLabel,
            value: _paymentStatus(l10n, job),
          ),
          _DetailLine(
            icon: Icons.account_balance_wallet_outlined,
            label: l10n.deliveryTotalLabel,
            value: MoneyFormat.egp(job.total, arabic: l10n.isArabic),
            strong: true,
          ),
        ],
      ),
    );
  }

  /// What the server says about the money, not what the delivery implies. A
  /// cash move whose collection nobody recorded says exactly that; a move
  /// confirmed by the customer still does not claim the cash was taken.
  static String _paymentStatus(AppLocalizations l10n, Job job) {
    if (!job.isCashOnDelivery) return l10n.paymentStatusPaid;
    final JobCash? cash = job.cash;
    if (cash == null) return l10n.paymentStatusNotRecorded;
    if (cash.isCollected) return l10n.paymentStatusCollected;
    if (cash.status == 'refused') return l10n.isArabic ? 'المستلم رفض الدفع' : 'Payment refused';
    if (cash.status == 'wrong_amount') return l10n.isArabic ? 'المبلغ مختلف' : 'Amount mismatch';
    return l10n.paymentStatusPartial(
      MoneyFormat.egp(cash.collectedAmount ?? 0, arabic: l10n.isArabic),
      MoneyFormat.egp(cash.amount, arabic: l10n.isArabic),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
    this.strong = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: AppSpacing.iconSm, color: AppColors.inkMuted),
          const SizedBox(width: AppSpacing.xs),
          Text(label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: strong
                  ? theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)
                  : theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// The decision, stuck to the bottom where a thumb is: one question, asked
/// once, with two answers of equal weight. Reporting a problem is not a
/// destructive act and does not look like one.
class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.l10n,
    required this.busy,
    required this.confirmed,
    required this.disputed,
    required this.onConfirm,
    required this.onReport,
    required this.onRate,
  });

  final AppLocalizations l10n;
  final bool busy;
  final bool confirmed;
  final bool disputed;
  final VoidCallback onConfirm;
  final VoidCallback onReport;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        // The bar's fill runs the whole window (it is a bar), but its buttons
        // stay on the content's width. Full-window buttons under a bounded column
        // were the one thing that still read as a stretched phone layout on a desk.
        child: WidePage(
          maxWidth: AppWide.accountPage,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // The question was asked three times - in the title, in the
              // status panel and here above the buttons. The title and the
              // status say it; the buttons are the answer (Hassan, section 11).
              if (!confirmed && !disputed) ...<Widget>[
                PrimaryActionButton(
                  label: l10n.confirmReceiptPrimary,
                  icon: Icons.check_rounded,
                  busy: busy,
                  onPressed: busy ? null : onConfirm,
                ),
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: busy ? null : onReport,
                  icon: const Icon(Icons.report_problem_outlined,
                      size: AppSpacing.iconMd),
                  label: Text(l10n.reportProblem),
                ),
              ],
              if (confirmed && !disputed)
                PrimaryActionButton(
                  label: l10n.rateAction,
                  icon: Icons.star_outline_rounded,
                  onPressed: onRate,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The last look before the move closes: what the button does, and a way back
/// that is a real button rather than a word in the corner.
class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      icon: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: const BoxDecoration(
            color: AppColors.greenTint, shape: BoxShape.circle),
        child:
            const Icon(Icons.inventory_2_outlined, color: AppColors.deepGreen),
      ),
      title: Text(l10n.confirmReceiptDialogTitle, textAlign: TextAlign.center),
      content: Text(
        l10n.confirmReceiptDialogBody,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
      actions: <Widget>[
        SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.confirmReceipt),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.reviewAgain),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
