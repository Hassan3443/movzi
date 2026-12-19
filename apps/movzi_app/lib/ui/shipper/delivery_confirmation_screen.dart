import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import 'dispute_dialog.dart';
import 'rating_screen.dart';

/// The shipper's side of the proof of delivery: the photos the driver took,
/// when it happened, and the two buttons that matter, "it arrived" and
/// "something went wrong".
class DeliveryConfirmationScreen extends ConsumerWidget {
  const DeliveryConfirmationScreen({required this.jobId, super.key});

  final String jobId;

  /// A last look before the move closes: the confirmation names what it costs,
  /// and the way back is the quiet button.
  Future<void> _confirmReceipt(
      BuildContext context, AppLocalizations l10n, String jobId) async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.receiptQuestion),
        content: Text(l10n.receiptConfirmBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.back),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.receiptConfirmYes),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => RatingScreen(jobId: jobId)),
    );
  }

  /// Files the dispute, then shows it on this screen: a report the reporter
  /// cannot see is a report he does not believe was sent.
  Future<void> _reportProblem(
      BuildContext context, WidgetRef ref, AppLocalizations l10n, String jobId) async {
    final Job? job = await showDialog<Job>(
      context: context,
      builder: (BuildContext context) => DisputeDialog(jobId: jobId),
    );
    if (job == null || !context.mounted) return;
    ref.read(jobDetailProvider(jobId).notifier).refresh();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.disputeSent)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(jobId));
    // Proof photos live behind the API's auth: absolute URL plus the bearer token.
    final ApiClient api = ref.watch(apiClientProvider);

    return Scaffold(
      // The app bar asked "did it arrive?" over a job whose dispute says it
      // arrived damaged. The title states the move's state instead.
      appBar: AppBar(
        title: Text(jobAsync.valueOrNull?.dispute != null
            ? l10n.disputeBanner
            : l10n.deliveryConfirmTitle),
      ),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () => ref.read(jobDetailProvider(jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) {
          final JobProof? proof = job.proof;
          return Column(
            children: <Widget>[
              Expanded(
                child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              AppSpacing.md,
            ),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.deepGreen,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                child: Column(
                  children: <Widget>[
                    // The hero states where the move stands, and it has to agree
                    // with what the page still offers: on a disputed job there is
                    // no receipt left to confirm, so the green "the driver logged
                    // delivery, confirm it" panel would be telling him to do the
                    // one thing this screen has just taken away.
                    Icon(
                      job.dispute != null
                          ? Icons.report_problem_rounded
                          : Icons.check_circle_rounded,
                      color: AppColors.onDark,
                      size: AppSpacing.statusBadge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // The app bar already asks the question; the hero answers it with
                    // where the trip stands, so the same sentence is not read twice.
                    Text(
                      job.dispute != null
                          ? l10n.deliveryDisputedState
                          : l10n.deliveryConfirmState,
                      style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.onDark),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      // The header has to agree with the notice below it: telling
                      // a customer to review photos on a job that has none is the
                      // contradiction the waiver note exists to prevent.
                      job.dispute != null
                          ? l10n.deliveryDisputedBody
                          : proof?.photosWaived == true
                              ? l10n.deliveryConfirmBodyWaived
                              : l10n.deliveryConfirmBody,
                      style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.onDarkMuted),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (job.dispute != null)
                SectionCard(
                  title: job.dispute!.isOpen ? l10n.disputeBanner : l10n.disputeResolvedLabel,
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
                            : (job.dispute!.note ?? l10n.disputeResolvedLabel),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              if (proof != null)
                SectionCard(
                  title: l10n.proofPhotos,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // A delivery closed without a photo says so, with the reason
                      // the app observed. An empty grid would let the customer
                      // assume evidence exists and find nothing when they look.
                      if (proof.photosWaived)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            decoration: BoxDecoration(
                              color: AppColors.warningTint,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                              border: Border.all(color: AppColors.warning),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(l10n.proofPhotosWaived,
                                    style: theme.textTheme.titleSmall),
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
                          ),
                        ),
                      if (proof.photoUrls.isNotEmpty)
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: <Widget>[
                            for (final String url in proof.photoUrls)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                child: Image.network(
                                  // Signed URL, no headers: an image tag cannot send a
                                  // bearer token, and a header would turn this into an
                                  // XHR the browser blocks cross-origin. The signature
                                  // is the permission.
                                  api.resolveMediaUrl(url),
                                  width: AppSpacing.photo,
                                  height: AppSpacing.photo,
                                  fit: BoxFit.cover,
                                  semanticLabel: l10n.proofPhotos,
                                  frameBuilder: (_, child, frame, sync) => sync || frame != null
                                      ? child
                                      : const SizedBox.square(
                                          dimension: AppSpacing.photo,
                                          child: ColoredBox(color: AppColors.greenTint)),
                                  errorBuilder:
                                      (BuildContext context, Object error, StackTrace? stack) {
                                    return Container(
                                      width: AppSpacing.photo,
                                      height: AppSpacing.photo,
                                      color: AppColors.greenTint,
                                      child: Icon(
                                        Icons.photo_outlined,
                                        semanticLabel: l10n.photoMissing,
                                        color: AppColors.inkMuted,
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      // Page 10 asks the receipt to name the driver and the amount
                      // the driver collected: the customer should not have to go
                      // back to the tracking screen to check who had their goods.
                      if (job.driverName != null)
                        DetailRow(label: l10n.driverLabel, value: job.driverName!),
                      DetailRow(
                        label: l10n.statusDelivered,
                        value: CairoDate.dateTime(proof.capturedAt, arabic: l10n.isArabic),
                      ),
                      DetailRow(
                        label: job.isCashOnDelivery ? l10n.payCash : l10n.payOnline,
                        value: MoneyFormat.egp(job.total, arabic: l10n.isArabic),
                      ),
                      DetailRow(
                        label: l10n.verificationStatus,
                        value: proof.otpVerified ? l10n.podOtpOk : l10n.notVerified,
                      ),
                    ],
                  ),
                ),
            ],
                ),
              ),
              // The two decisions a receiver makes sit at the bottom of the screen: a
              // short proof card used to leave them stranded halfway up a blank page.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
              // Page 10: ask the question, and confirm before closing. The button
              // used to say «أكّد الاستلام» and go straight to the rating, so a
              // customer with a missing box had no moment to say so.
              // The question is only asked while it can be answered. Once the
              // shipper has disputed, the dispute card above is the state of the
              // move, and a question with no buttons under it is a loose end.
              if (job.dispute == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    l10n.receiptQuestion,
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              // A disputed delivery is not confirmed. The question above and this
              // button are what the shipper answered by disputing; leaving them
              // here lets one tap erase the complaint he just made.
              if (job.dispute == null)
                PrimaryActionButton(
                  label: l10n.confirmReceipt,
                  icon: Icons.check_rounded,
                  height: AppSpacing.touchLarge,
                  onPressed: () => _confirmReceipt(context, l10n, job.id),
                ),
              const SizedBox(height: AppSpacing.sm),
              // "Something went wrong" used to open a note that admitted nothing
              // was sent. It now asks for the one thing ops needs - what happened -
              // and files it, which takes the job out of the normal flow on both
              // sides until MOVZI decides.
              if (job.dispute == null)
                PrimaryActionButton(
                  label: l10n.reportProblem,
                  tone: ActionTone.danger,
                  height: AppSpacing.driverTouch,
                  onPressed: () => _reportProblem(context, ref, l10n, job.id),
                ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
