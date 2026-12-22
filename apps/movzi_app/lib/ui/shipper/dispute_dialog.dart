import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/models/job.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/photo_picker.dart';
import '../shared/primary_action_button.dart';

/// "Something went wrong", as a form rather than a shrug.
///
/// A scrollable sheet on a phone and a centred dialog on a wide window (see
/// `showSheet`), because a 500-character description typed into a 320-wide
/// alert is a form nobody finishes. The category is required and travels as a
/// stable identifier, so the same complaint reads the same to ops whatever
/// language the customer was using. The reason is the shipper's own sentence
/// and it is required: ops cannot act on "something happened".
class DisputeDialog extends ConsumerStatefulWidget {
  const DisputeDialog({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends ConsumerState<DisputeDialog> {
  final TextEditingController _reason = TextEditingController();
  final List<String> _photos = <String>[];
  String? _category;
  bool _busy = false;
  String? _error;

  /// The complaint the server accepted. Held so the success state can name the
  /// move it belongs to, and so the caller gets the job back when the customer
  /// closes the sheet - a report the reporter cannot see is a report he does
  /// not believe was sent.
  Job? _sent;

  static const int _maxPhotos = 4;

  /// The shortest reason the API accepts, so the button and the server agree.
  static const int _minReason = 3;

  bool get _canSend =>
      !_busy && _category != null && _reason.text.trim().length >= _minReason;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _addPhoto({required bool fromGallery}) async {
    const PhotoPicker picker = PhotoPicker();
    final String? path =
        fromGallery ? await picker.pickFromGallery() : await picker.pickFromCamera();
    if (path == null || !mounted) return;
    setState(() => _photos.add(path));
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Job job = await ref.read(jobRepositoryProvider).raiseDispute(
            jobId: widget.jobId,
            reason: _reason.text.trim(),
            category: _category,
            photoPaths: _photos,
          );
      if (!mounted) return;
      // Nothing is called successful until the server says so: the success state
      // is drawn from the job it returned, not from the tap.
      setState(() {
        _busy = false;
        _sent = job;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      // The form stays exactly as it was: a failed upload must not cost the
      // customer the sentence he just wrote or the photos he just took.
      setState(() {
        _busy = false;
        _error = errorMessage(context, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final Job? sent = _sent;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.xs,
                0,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(l10n.disputeSheetTitle, style: theme.textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.micro),
                        Row(
                          children: <Widget>[
                            MoveRef(id: widget.jobId),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              // Only while the form is open: once it is filed the
                              // body says what happens next, and the same sentence
                              // twice in one sheet reads like a rendering fault.
                              child: Text(
                                sent == null ? l10n.disputeSubtitle : '',
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(sent),
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (sent != null)
              Flexible(child: _Success(l10n: l10n, job: sent))
            else ...<Widget>[
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(l10n.disputeCategoryLabel, style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          for (final (String id, String label, IconData icon) in <(
                            String,
                            String,
                            IconData
                          )>[
                            ('damaged', l10n.disputeCatDamaged, Icons.broken_image_outlined),
                            ('missing', l10n.disputeCatMissing, Icons.inventory_2_outlined),
                            (
                              'not_delivered',
                              l10n.disputeCatNotDelivered,
                              Icons.location_off_outlined
                            ),
                            ('amount', l10n.disputeCatAmount, Icons.payments_outlined),
                            ('driver', l10n.disputeCatDriver, Icons.person_outline_rounded),
                            ('other', l10n.disputeCatOther, Icons.more_horiz_rounded),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              avatar: Icon(
                                icon,
                                size: AppSpacing.iconSm,
                                color: _category == id ? AppColors.onDark : AppColors.deepGreen,
                              ),
                              selected: _category == id,
                              // The fill is the selected state; the stock checkmark
                              // draws a grey disc over the icon and says it twice.
                              showCheckmark: false,
                              onSelected: _busy
                                  ? null
                                  : (bool on) => setState(() => _category = on ? id : null),
                            ),
                        ],
                      ),
                      if (_category == null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xxs),
                          child: Text(
                            l10n.disputeCategoryRequired,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.inkMuted),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      Text(l10n.disputeDetailsLabel, style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xs),
                      TextField(
                        controller: _reason,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 500,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: l10n.disputeDetailsHint,
                          helperText: _reason.text.trim().length >= _minReason
                              ? null
                              : l10n.disputeReasonRequired,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(l10n.disputePhotosTitle, style: theme.textTheme.titleSmall),
                                Text(
                                  l10n.disputePhotosHelp,
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: <Widget>[
                          for (final String photo in _photos)
                            PhotoTile(
                              path: photo,
                              size: 72,
                              onRemove: _busy ? null : () => setState(() => _photos.remove(photo)),
                            ),
                          if (_photos.length < _maxPhotos) ...<Widget>[
                            _AddTile(
                              icon: Icons.photo_camera_outlined,
                              onTap: _busy ? null : () => _addPhoto(fromGallery: false),
                            ),
                            _AddTile(
                              icon: Icons.photo_library_outlined,
                              onTap: _busy ? null : () => _addPhoto(fromGallery: true),
                            ),
                          ],
                        ],
                      ),
                      if (_error != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: PrimaryActionButton(
                  label: l10n.disputeSubmit,
                  icon: Icons.send_rounded,
                  busy: _busy,
                  onPressed: _canSend ? _send : null,
                ),
              ),
            ],
            if (sent != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: PrimaryActionButton(
                  label: l10n.disputeFollowUpAction,
                  icon: Icons.fact_check_outlined,
                  onPressed: () => Navigator.of(context).pop(sent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.greenTint,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: Icon(icon, color: AppColors.deepGreen, size: AppSpacing.iconLg),
      ),
    );
  }
}

/// Sent, and confirmed by the server. It names the move and what happens next
/// instead of promising a response time nobody has agreed to.
class _Success extends StatelessWidget {
  const _Success({required this.l10n, required this.job});

  final AppLocalizations l10n;
  final Job job;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(color: AppColors.successTint, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, color: AppColors.success, size: AppSpacing.iconLg),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(l10n.disputeSuccessTitle,
              style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            l10n.disputeSuccessBody,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          // No second reference chip: the header already carries the move's,
          // and two identical chips in one sheet read as two different numbers.
          // The line below tells the customer what that number is for. There is no
          // separate complaint number anywhere in the system - the complaint is
          // the move - so this is the one identifier that is real.
          Text(
            l10n.disputeSuccessRefHint,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
