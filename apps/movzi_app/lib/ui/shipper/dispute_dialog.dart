import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/models/job.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/photo_picker.dart';

/// "Something went wrong", as a form rather than a shrug.
///
/// The reason is the shipper's own sentence and it is required: ops cannot act
/// on "something happened", and the driver is shown these words, so they have
/// to say something. Photos are optional because a missing box can be described
/// and a damaged one can be photographed, and whichever it is, he is in a hurry.
class DisputeDialog extends ConsumerStatefulWidget {
  const DisputeDialog({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends ConsumerState<DisputeDialog> {
  final TextEditingController _reason = TextEditingController();
  final List<String> _photos = <String>[];
  bool _busy = false;
  String? _error;

  static const int _maxPhotos = 4;

  /// The shortest reason the API accepts, so the button and the server agree.
  static const int _minReason = 3;

  bool get _canSend => !_busy && _reason.text.trim().length >= _minReason;

  @override
  void initState() {
    super.initState();
    // The button follows the field, not a copy of it: typing is what enables it.
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _addPhoto({required bool fromGallery}) async {
    const PhotoPicker picker = PhotoPicker();
    final String? path = fromGallery
        ? await picker.pickFromGallery()
        : await picker.pickFromCamera();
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
            photoPaths: _photos,
          );
      if (!mounted) return;
      Navigator.of(context).pop(job);
    } on ApiException catch (error) {
      if (!mounted) return;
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
    return AlertDialog(
      title: Text(l10n.disputeTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                controller: _reason,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: l10n.disputeReasonHint,
                  // The requirement is stated before he tries to send, not after.
                  helperText: _canSend ? null : l10n.disputeReasonRequired,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Text(l10n.disputePhotosOptional, style: theme.textTheme.titleSmall),
                  const Spacer(),
                  if (_photos.length < _maxPhotos)
                    TextButton.icon(
                      onPressed: _busy ? null : () => _addPhoto(fromGallery: true),
                      icon: const Icon(Icons.photo_library_outlined, size: AppSpacing.iconSm),
                      label: Text(l10n.disputeAddPhoto),
                    ),
                ],
              ),
              if (_photos.isNotEmpty)
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final String photo in _photos)
                      PhotoTile(
                        path: photo,
                        size: 64,
                        onRemove: _busy ? null : () => setState(() => _photos.remove(photo)),
                      ),
                  ],
                ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(_error!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _canSend ? _send : null,
          child: _busy
              ? const SizedBox(
                  width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l10n.disputeSubmit),
        ),
      ],
    );
  }
}
