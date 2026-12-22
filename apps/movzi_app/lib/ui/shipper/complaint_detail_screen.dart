import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:movzi_app/core/material.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/complaint.dart';
import '../../data/state/complaints_controller.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/job_card.dart';
import '../shared/delivery_evidence_gallery.dart';
import '../shared/money_text.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import '../shared/wide_page.dart';
import '../shared/photo_picker.dart';
import 'appeal_screen.dart';
import 'complaint_labels.dart';
import 'tracking_screen.dart';

/// One complaint, followed (coverage spec §10).
///
/// Everything on this screen is something the system recorded: the steps are the
/// events on the job, the decision is what ops wrote, and the money is the line
/// the decision promised, shown as approved and as paid separately. A step that
/// has not happened is drawn open, never as done.
///
/// §10.3 (ops asking the customer for more information) is not here on purpose:
/// the backend has no such request, no reply field and no photo path tied to a
/// complaint. A panel with nothing behind it would be a promise the system
/// cannot keep.
class ComplaintDetailScreen extends ConsumerWidget {
  const ComplaintDetailScreen({required this.jobId, super.key});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<ComplaintDetail> detail = ref.watch(complaintDetailProvider(jobId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.complaintDetailTitle)),
      body: WidePage(
        child: AsyncStateView<ComplaintDetail>(
          value: detail,
          onRetry: () => ref.invalidate(complaintDetailProvider(jobId)),
          builder: (BuildContext context, ComplaintDetail data) => _Body(detail: data),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.detail});

  final ComplaintDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final Complaint complaint = detail.complaint;
    final String ref6 = isolateLtr(MoveRef.shortRef(complaint.jobId));
    final String? category = disputeCategoryLabel(l10n, complaint.category);
    final String? outcome = complaintOutcomeLabel(l10n, complaint.outcome);

    return ListView(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xxl),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.complaintAboutMove(ref6),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            StatusBadge(
              label: complaintStateLabel(l10n, complaint.state),
              tone: complaintStateTone(complaint.state),
            ),
          ],
        ),
        if (complaint.raisedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              l10n.complaintRaisedOn(
                CairoDate.dateTime(complaint.raisedAt!, arabic: l10n.isArabic),
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ),
        const SizedBox(height: AppSpacing.md),

        // Ops asked something and is waiting: this is the only thing on the screen
        // the customer has to act on, so it comes before the status.
        if (complaint.infoRequest != null) ...<Widget>[
          _InfoRequestCard(
            request: complaint.infoRequest!,
            onAnswer: () => _answerInfo(context, ref, complaint.jobId),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        // What is happening now, in one line the customer can stop at - unless
        // the question above already says it. The same sentence printed twice,
        // once above the request and once under it, read as two requests
        // (Hassan, section 14).
        if (complaint.infoRequest == null || !complaint.isOpen)
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                complaint.isOpen
                    ? l10n.complaintStatusOpenSummary
                    : (outcome ?? complaintStateLabel(l10n, complaint.state)),
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                complaint.isAwaitingInfo
                    // It is not with the review team: it is with him. Saying
                    // "waiting for our team's decision" while a question sits above
                    // it is the screen contradicting itself.
                    ? l10n.complaintAwaitingInfoBody
                    : complaint.isOpen
                        ? l10n.complaintStatusOpenBody
                        : (complaint.note?.isNotEmpty == true
                            ? complaint.note!
                            : l10n.complaintAwaitingDecision),
                style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.complaintTimelineTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              for (final ComplaintStep step in detail.timeline)
                _TimelineRow(
                  label: complaintStepLabel(l10n, step.type),
                  icon: complaintStepIcon(step.type),
                  at: step.at,
                  done: step.isDone,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.complaintOriginalTitle, style: theme.textTheme.titleSmall),
              if (category != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    category,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              if (complaint.reason.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    complaint.reason,
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
              if (complaint.photos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: DeliveryEvidenceGallery(
                    title: l10n.complaintPhotosTitle,
                    urls: complaint.photos,
                    // The server signs these, so the URL needs no header; it still
                    // has to be absolute before an image tag can fetch it.
                    resolve: ref.watch(apiClientProvider).resolveMediaUrl,
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TrackingScreen(jobId: complaint.jobId),
                    ),
                  ),
                  icon: const Icon(Icons.local_shipping_outlined, size: AppSpacing.iconSm),
                  label: Text(l10n.complaintViewMove),
                ),
              ),
            ],
          ),
        ),

        if (complaint.resolvedAt != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l10n.complaintResolutionTitle, style: theme.textTheme.titleSmall),
                if (outcome != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      outcome,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    l10n.complaintDecidedOn(
                      CairoDate.dateTime(complaint.resolvedAt!, arabic: l10n.isArabic),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                // Approved and paid are different facts. An amount the customer
                // has not received is not shown as money in hand.
                if (complaint.compensation != null)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.complaintCompensationApproved,
                          style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                        ),
                      ),
                      MoneyText(
                        complaint.compensation!.amount,
                        arabic: l10n.isArabic,
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                if (complaint.compensation != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      complaint.compensation!.isPaid
                          ? l10n.complaintCompensationPaid
                          : l10n.complaintCompensationPending,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: complaint.compensation!.isPaid
                            ? AppColors.deepGreen
                            : AppColors.inkMuted,
                      ),
                    ),
                  )
                else
                  Text(
                    l10n.complaintNoCompensation,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
              ],
            ),
          ),
        ],

        // The appeal: shown only when the backend says this customer can still
        // raise one, and otherwise described by what already happened.
        if (detail.appeal.eligible) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.complaintAppealHint,
                  style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                ),
                if (detail.appeal.deadline != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      l10n.complaintAppealDeadline(
                        CairoDate.dateTime(detail.appeal.deadline!, arabic: l10n.isArabic),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                PrimaryActionButton(
                  label: l10n.complaintAppealButton,
                  icon: Icons.campaign_outlined,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AppealScreen(jobId: complaint.jobId),
                      ),
                    );
                    ref.invalidate(complaintDetailProvider(complaint.jobId));
                    ref.read(complaintsProvider.notifier).load();
                  },
                ),
              ],
            ),
          ),
        ] else if (complaint.appealStatus != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            child: Row(
              children: <Widget>[
                const Icon(Icons.campaign_outlined, size: AppSpacing.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    complaint.appealStatus == 'open'
                        ? l10n.complaintAppealRaised
                        : complaint.appealStatus == 'overturned'
                            ? l10n.complaintAppealOverturned
                            : l10n.complaintAppealUpheld,
                    style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.icon,
    required this.done,
    this.at,
  });

  final String label;
  final IconData icon;
  final DateTime? at;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final Color tone = done ? AppColors.deepGreen : AppColors.inkMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: <Widget>[
          Icon(done ? icon : Icons.radio_button_unchecked, size: AppSpacing.iconSm, color: tone),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: done ? AppColors.ink : AppColors.inkMuted,
                fontWeight: done ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            at != null
                ? CairoDate.dateTime(at!, arabic: l10n.isArabic)
                : l10n.complaintStepPending,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// The question ops asked, and the one action that answers it.
class _InfoRequestCard extends StatelessWidget {
  const _InfoRequestCard({required this.request, required this.onAnswer});

  final ComplaintInfoRequest request;
  final VoidCallback onAnswer;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.mark_email_unread_outlined,
                  size: AppSpacing.iconMd, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.complaintAwaitingInfoTitle,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(l10n.complaintAwaitingInfoBody,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.xs),
          // What was actually asked, in the reviewer's words, not a summary of them.
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.warningTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Text(request.body, style: theme.textTheme.bodyMedium),
          ),
          if (request.requestedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                CairoDate.dateTime(request.requestedAt!, arabic: l10n.isArabic),
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryActionButton(
            label: l10n.complaintAddInfoAction,
            icon: Icons.edit_note_rounded,
            height: AppSpacing.driverTouch,
            onPressed: onAnswer,
          ),
        ],
      ),
    );
  }
}

/// The answer sheet: text and up to four photos, sent to the complaint he already has.
Future<void> _answerInfo(BuildContext context, WidgetRef ref, String jobId) async {
  final bool? sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) => _AnswerInfoSheet(jobId: jobId),
  );
  if (sent == true && context.mounted) {
    ref.invalidate(complaintDetailProvider(jobId));
    ref.invalidate(complaintsProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).complaintInfoSent)),
    );
  }
}

class _AnswerInfoSheet extends ConsumerStatefulWidget {
  const _AnswerInfoSheet({required this.jobId});

  final String jobId;

  @override
  ConsumerState<_AnswerInfoSheet> createState() => _AnswerInfoSheetState();
}

class _AnswerInfoSheetState extends ConsumerState<_AnswerInfoSheet> {
  final TextEditingController _text = TextEditingController();
  final List<String> _photos = <String>[];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    const PhotoPicker picker = PhotoPicker();
    final String? path = await picker.pickFromCamera();
    if (path == null) return;
    setState(() => _photos.add(path));
  }

  Future<void> _send() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_text.text.trim().length < 2) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(complaintRepositoryProvider)
          .answerInfo(widget.jobId, _text.text.trim(), _photos);
      if (mounted) Navigator.of(context).pop(true);
    } on Object {
      // The upload can fail on a bad connection; the words stay in the field so
      // the customer is not asked to type them again.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.complaintInfoSendFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.screen,
        right: AppSpacing.screen,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.complaintAddInfoAction,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(labelText: l10n.complaintInfoFieldLabel),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_photos.isNotEmpty)
            Wrap(
              spacing: AppSpacing.xs,
              children: <Widget>[
                for (final String photo in _photos)
                  Chip(
                    label: Text(photo.split('/').last, overflow: TextOverflow.ellipsis),
                    onDeleted: _busy ? null : () => setState(() => _photos.remove(photo)),
                  ),
              ],
            ),
          if (_photos.length < 4)
            OutlinedButton.icon(
              onPressed: _busy ? null : _addPhoto,
              icon: const Icon(Icons.add_a_photo_outlined, size: AppSpacing.iconSm),
              label: Text(l10n.complaintInfoAddPhoto),
            ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger)),
          ],
          const SizedBox(height: AppSpacing.sm),
          PrimaryActionButton(
            label: l10n.complaintInfoSend,
            busy: _busy,
            height: AppSpacing.driverTouch,
            onPressed: _busy ? null : _send,
          ),
        ],
      ),
    );
  }
}
