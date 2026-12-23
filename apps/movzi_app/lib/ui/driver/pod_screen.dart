import 'dart:convert';

import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:movzi_app/ui/driver/pod_success_screen.dart';
import 'package:movzi_app/ui/driver/recipient_sign_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/local/location_service.dart';
import '../../data/local/offline_queue.dart';
import '../../data/models/job.dart';
import '../../data/models/zone.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/sync_controller.dart';
import '../../data/state/zones_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/wide_page.dart';
import '../shared/photo_picker.dart';
import '../shared/primary_action_button.dart';
import '../shared/movzi_dialog.dart';
import '../shared/section_card.dart';
import '../shared/responsive_sheet.dart';
import '../shared/otp_boxes.dart';

/// Proof of delivery, in the order the server checks it: the receiver's code,
/// then photos, then a signature on the screen, all taken where the drop-off
/// actually is.
///
/// The 500 m rule is enforced by the API, but it is checked here first: a
/// driver who is two kilometres away should be told to drive, not have a
/// four-photo upload rejected at the end.
class PodScreen extends ConsumerStatefulWidget {
  const PodScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<PodScreen> createState() => _PodScreenState();
}

class _PodScreenState extends ConsumerState<PodScreen> {
  static const double _geofenceMeters = AppLimits.deliveryRadiusMeters;

  final TextEditingController _code = TextEditingController();
  // The code field keeps the focus when the code is wrong, so the driver can
  // type again without hunting for the box he just filled.
  final FocusNode _codeFocus = FocusNode();
  final List<String> _photos = <String>[];

  int _step = 0;

  /// The driver's own statement that this phone cannot take a photo. A device
  /// fault must never trap a delivery; the job records that it was waived.
  bool _photosWaived = false;
  bool _busy = false;

  /// Signed by the recipient on his own screen, or by whoever the driver handed
  /// the pad to. Both count; neither is checked for authenticity.
  bool get _signed => _recipientPng != null;
  bool _cashBusy = false;
  /// True while the cash confirmation dialog is open, so a second tap on
  /// «حصّلت المبلغ» cannot stack a second dialog over it.
  bool _cashDialogOpen = false;
  /// Set from the first tap on «أكّد التسليم» until the submit settles, so two
  /// taps cannot open two dialogs and queue the same proof twice.
  bool _submitting = false;

  /// Set when the recipient signed on his own screen. The image is the one the
  /// proof will carry; the driver's pad stays untouched.
  Uint8List? _recipientPng;

  /// Set once the proof is away (sent or queued). The screen becomes the
  /// delivery's record instead of the flow that produced it.
  bool _done = false;
  Job? _submitted;
  bool _otpOk = false;
  bool _otpError = false;
  String? _error;
  String? _notice;
  bool _queued = false;
  double? _distanceMeters;

  /// What the pre-flight found. Null until the location check answers, so the
  /// card never claims a fix it has not got.
  bool? _hasFix;

  @override
  void initState() {
    super.initState();
    // Asked when the flow opens, not when the driver submits: the door is the
    // worst place to learn the job was never closeable.
    _checkPreflight();
  }

  Future<void> _checkPreflight() async {
    final LocationFix? fix = await ref.read(locationServiceProvider).current();
    if (mounted) {
      setState(() => _hasFix = fix != null);
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  /// The condition photos, captured at the door. The policy treats a late
  /// capture as a warning rather than a refusal, so a driver who learns here
  /// that the baseline is missing can take it now instead of driving back.
  Future<void> _captureCondition({required bool fromGallery}) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    const PhotoPicker picker = PhotoPicker();
    final String? path =
        fromGallery ? await picker.pickFromGallery() : await picker.pickFromCamera();
    if (!mounted) {
      return;
    }
    if (path == null) {
      setState(() => _error = l10n.podPhotoUnavailable);
      return;
    }
    final LocationFix? fix = await ref.read(locationServiceProvider).current();
    if (!mounted) {
      return;
    }
    if (fix == null) {
      setState(() => _error = l10n.errLocationDenied);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(jobRepositoryProvider).submitConditionPhotos(
            jobId: widget.jobId,
            photoPaths: <String>[path],
            lat: fix.lat,
            lng: fix.lng,
            capturedAt: DateTime.now().toUtc(),
          );
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ref.invalidate(jobDetailProvider(widget.jobId));
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = l10n.errUnknown;
        });
      }
    }
  }

  Future<void> _verifyCode() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_code.text.trim().length < AppLimits.deliveryDigits) {
      setState(() => _error = l10n.invalidCode);
      _codeFocus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final bool ok =
        await ref.read(jobDetailProvider(widget.jobId).notifier).verifyOtp(_code.text.trim());
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _otpOk = ok;
      final failure = ref.read(jobDetailProvider(widget.jobId).notifier).lastError;
      _error = failure?.code == 'pod_otp_locked' && !ok
          ? (l10n.isArabic ? 'الكود اتوقف. تواصل مع الدعم لإصدار كود جديد للمستلم.' : 'Code locked. Contact support for a new recipient code.')
          : ok
          ? null
          : failure != null && failure.failure != ApiFailure.validation
              ? errorMessage(context, failure)
              : l10n.podOtpWrong;
      if (ok) {
        _step = 1;
      }
    });
  }

  // The camera keeps the tile and stays one tap: it is what a driver uses at the
  // door almost every time. The gallery is a second, visible tap of its own
  // rather than a fallback inside this one, because a picker started after an
  // await has lost the tap that lets it open - chained, it fails in silence.
  Future<void> _addPhoto() => _addPhotoWith((PhotoPicker picker) => picker.pickFromCamera());

  Future<void> _addFromGallery() =>
      _addPhotoWith((PhotoPicker picker) => picker.pickFromGallery());

  Future<void> _addPhotoWith(Future<String?> Function(PhotoPicker) pick) async {
    if (_photos.length >= AppLimits.photos) {
      return;
    }
    final String? path = await pick(const PhotoPicker());
    if (!mounted) {
      return;
    }
    if (path == null) {
      // A device fault must never look like a dead button: say what happened and
      // what he can do, so he is not standing at a door with no way forward. A
      // denied camera gets the recovery steps, not just a shrug.
      setState(() => _error = AppLocalizations.of(context).podPhotoUnavailable);
      await showCaptureFailure(context);
      return;
    }
    // The door is the worst place to find out the photo is blurred: look at it
    // first, and take it again from here if it is.
    final CaptureDecision decision = await showCapturePreview(context, path: path);
    if (!mounted) return;
    if (decision != CaptureDecision.use) {
      if (decision == CaptureDecision.retake) await _addPhoto();
      return;
    }
    setState(() {
      _photos.add(path);
      _error = null;
    });
  }

  Future<double?> _distanceToDropoff(Job job) async {
    final List<Zone> zones = ref.read(zonesProvider).valueOrNull ?? const <Zone>[];
    Zone? dropoff;
    for (final Zone zone in zones) {
      if (zone.id == job.dropoffZoneId) {
        dropoff = zone;
      }
    }
    if (dropoff == null) {
      // Without the zone's coordinates the server still checks; do not block
      // the driver on a missing client-side datum.
      return null;
    }
    final LocationFix? fix = await ref.read(locationServiceProvider).current();
    if (fix == null) {
      return null;
    }
    return ref.read(locationServiceProvider).distanceMeters(
          fromLat: fix.lat,
          fromLng: fix.lng,
          toLat: dropoff.lat,
          toLng: dropoff.lng,
        );
  }

  /// Asks before waiving, and says what the job will show afterwards.
  Future<void> _confirmPhotoWaiver() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.podWaiveTitle),
        content: Text(l10n.podWaiveBody),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.podWaiveConfirm),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      setState(() => _photosWaived = true);
    }
  }

  /// «فيه مشكلة»: the receiver will not take the load, or will not sign for it.
  /// The app cannot close the move on a refusal, so it says that plainly and
  /// connects the driver to the shipper, who is the party that can decide.
  Future<void> _problemSheet(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? phone = job.shipperPhone;
    await showSheet<void>(
      context,
      showDragHandle: true,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.none,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.podProblemTitle, style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.podProblemBody, style: Theme.of(sheet).textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              if (phone != null && phone.isNotEmpty)
                PrimaryActionButton(
                  label: l10n.callShipper,
                  icon: Icons.call_rounded,
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    launchUrl(Uri(scheme: 'tel', path: phone));
                  },
                )
              else
                Text(l10n.podProblemNoNumber,
                    style: Theme.of(sheet).textTheme.bodySmall),
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: () => Navigator.of(sheet).pop(),
                child: Text(l10n.close),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The phone changes hands. The recipient gets a screen of his own - his name,
  /// the shipment, what signing means, what he pays - with none of the driver's
  /// money or navigation on it. What comes back is either his signature image or
  /// the fact that he would not sign, which goes to the problem sheet.
  Future<void> _handOver(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RecipientSignOutcome? outcome =
        await Navigator.of(context).push<RecipientSignOutcome>(
      MaterialPageRoute<RecipientSignOutcome>(
        fullscreenDialog: true,
        builder: (BuildContext context) => RecipientSignScreen(
          recipientName: job.receiverName,
          shipmentRef: job.shortRef,
          amountLabel: job.isCashOnDelivery
              ? MoneyFormat.egp(job.total, arabic: l10n.isArabic)
              : null,
        ),
      ),
    );
    if (outcome == null || !mounted) {
      return;
    }
    if (outcome.reportedProblem) {
      await _problemSheet(job);
      return;
    }
    setState(() {
      _recipientPng = outcome.png;
      _error = null;
    });
  }

  /// The door closes on a confirmed handover, so the last tap asks one question
  /// with the facts in front of it rather than closing on a slip of the finger.
  Future<void> _confirmAndSubmit(Job job) async {
    // One handover, one receipt. The button disables on _busy, but a second tap
    // can land in the same frame as the first, before that setState runs, and two
    // dialogs would then each call the submit - the queue would hold the same
    // proof twice and the job would be closed twice. The flag is the guard for
    // that gap; it is set here, not after the dialog, because the dialog itself
    // is the window.
    if (_busy || _queued || _submitting) {
      return;
    }
    _submitting = true;
    final AppLocalizations l10n = AppLocalizations.of(context);
    // Closing a move cannot be undone, so the way back says what it is - review
    // the photos - rather than «إلغاء», and the dialog is not dismissible by
    // tapping outside it.
    final bool ok = await showMovziConfirm(
      context,
      title: l10n.podFinalConfirmTitle,
      message: l10n.podFinalConfirmBody,
      confirmLabel: l10n.podSubmit,
      cancelLabel: l10n.podFinalConfirmReview,
      dismissible: false,
    );
    if (!ok || !mounted) {
      _submitting = false;
      return;
    }
    await _submit();
    // _submit owns the flag from here: it clears it on every path that returns
    // the driver to this screen, and leaves it set once the proof is queued or
    // sent, where a second tap must do nothing.
    if (mounted && !_busy && !_queued) {
      _submitting = false;
    }
  }

  /// The driver says he has the money. The amount is the job's own price, sent
  /// by the server; the app never types it. The key makes a retry the same
  /// confirmation instead of a second row, and nothing here writes to the
  /// wallet: the cash commission was already written when the job completes.
  Future<void> _recordCash(Job job) async {
    // Same guard as the submit: the dialog is a window, and a second tap inside
    // it would stack a second confirmation over the first.
    if (_cashBusy || _cashDialogOpen) {
      return;
    }
    _cashDialogOpen = true;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await showMovziConfirm(
      context,
      title: l10n.podCashDueTitle,
      message: l10n.cashConfirmBody(
          MoneyFormat.egp(job.total, arabic: l10n.isArabic)),
      confirmLabel: l10n.podCashYes,
      cancelLabel: l10n.podCashNotYet,
    );
    _cashDialogOpen = false;
    if (!ok || !mounted) {
      return;
    }
    setState(() => _cashBusy = true);
    try {
      await ref.read(driverRepositoryProvider).recordCashCollection(
            jobId: job.id,
            status: 'collected',
            key: 'cash-${job.id}-collected',
          );
      await ref.read(jobDetailProvider(job.id).notifier).refresh();
      if (!mounted) return;
      setState(() => _cashBusy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _cashBusy = false);
      setState(() => _error = errorMessage(context, error));
    }
  }

  /// A driver whose handover goes wrong cannot close the job, and the three
  /// things that can go wrong with the money are the backend's own statuses.
  /// The note is required because ops has to read what happened at the door.
  Future<void> _reportCashProblem(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController note = TextEditingController();
    final String? status = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.cashProblemTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: note,
              maxLines: 3,
              decoration: InputDecoration(hintText: l10n.cashProblemOpsNote),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
          FilledButton(
            // The money did not come: the backend's own status for it. A note
            // is what ops reads, so an empty one is not accepted as an answer.
            onPressed: () => note.text.trim().isEmpty
                ? null
                : Navigator.of(context).pop('refused'),
            child: Text(l10n.cashProblemAction),
          ),
        ],
      ),
    );
    if (status == null || !mounted) {
      return;
    }
    setState(() => _cashBusy = true);
    try {
      await ref.read(driverRepositoryProvider).recordCashCollection(
            jobId: job.id,
            status: status,
            note: note.text,
            key: 'cash-${job.id}-$status',
          );
      await ref.read(jobDetailProvider(job.id).notifier).refresh();
      if (!mounted) return;
      setState(() => _cashBusy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _cashBusy = false);
      setState(() => _error = errorMessage(context, error));
    }
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_signed) {
      setState(() => _error = l10n.podSignatureRequired);
      return;
    }
    if (_photos.length < AppLimits.minConditionPhotos && !_photosWaived) {
      setState(() => _error = l10n.conditionNeedTwo);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });

    final AsyncValue<Job> jobAsync = ref.read(jobDetailProvider(widget.jobId));
    final Job? job = jobAsync.valueOrNull;
    if (job == null) {
      setState(() {
        _busy = false;
        _error = l10n.errUnknown;
      });
      return;
    }

    final LocationFix? fix = await ref.read(locationServiceProvider).current();
    if (!mounted) {
      return;
    }
    if (fix == null) {
      setState(() {
        _busy = false;
        _error = l10n.errLocationDenied;
      });
      return;
    }

    final double? distance = await _distanceToDropoff(job);
    if (!mounted) {
      return;
    }
    if (distance != null && distance > _geofenceMeters) {
      setState(() {
        _busy = false;
        _distanceMeters = distance;
        _error = l10n.podGeofenceWarning(distance.round().toString());
      });
      return;
    }

    // One source: the signature the recipient drew on his own screen. There is no
    // second canvas to fall back to, so a blank image cannot be sent by accident.
    final List<int>? png = _recipientPng;
    if (png == null) {
      setState(() {
        _busy = false;
        _error = l10n.podSignatureRequired;
      });
      return;
    }

    // The evidence is complete now, so this is the capture moment. It travels
    // with the proof whether it goes out immediately or waits in the queue, and
    // the API judges a replayed proof against it.
    final DateTime capturedAt = DateTime.now().toUtc();
    try {
      // Called on the repository, not through the job controller: the proof
      // needs its network failure surfaced so it can be queued rather than
      // collapsed into a generic "action failed".
      await ref.read(jobRepositoryProvider).submitPod(
            jobId: widget.jobId,
            photoPaths: _photos,
            signaturePng: png,
            lat: fix.lat,
            lng: fix.lng,
            capturedAt: capturedAt,
            photosWaived: _photosWaived,
            waiverReason: _photosWaived
                ? (PhotoPicker.lastFailure ?? 'no_camera')
                : null,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _queued = false;
      });
      ref.invalidate(jobDetailProvider(widget.jobId));
      ref.invalidate(walletProvider);
      // The door is not the place to drop the driver back on a list with no word
      // about what just happened: the screen becomes the receipt.
      setState(() {
        _done = true;
        _submitted = job;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
        // No signal at the door: keep the evidence on the phone and let the
        // queue send it. Nothing is lost and the driver can drive away.
        await ref.read(offlineQueueProvider).enqueue(
              QueuedOp.proof(
                jobId: widget.jobId,
                photoPaths: _photos,
                signaturePngBase64: base64Encode(png),
                lat: fix.lat,
                lng: fix.lng,
                capturedAt: capturedAt,
              ),
            );
        await ref.read(syncProvider.notifier).refreshCount();
        ref.read(syncProvider.notifier).startLoop();
        if (!mounted) {
          return;
        }
        setState(() {
          _busy = false;
          _queued = true;
          _notice = l10n.podOfflineQueued;
        });
        return;
      }
      setState(() {
        _busy = false;
        _error = errorMessage(context, error);
      });
    } on Object {
      // Anything the API layer did not classify - a body that is not the job it
      // promised, say - used to escape here and leave the screen busy forever,
      // with the driver watching a button that never answers. He gets a sentence
      // and his evidence stays on the phone.
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = l10n.errUnknown;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));

    if (!_otpOk && jobAsync.valueOrNull?.podOtpVerified == true && !_busy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _busy || _otpOk || ref.read(jobDetailProvider(widget.jobId)).valueOrNull?.podOtpVerified != true) return;
        setState(() {
          _otpOk = true;
          if (_step == 0) _step = 1;
        });
      });
    }
    if (_done && _submitted != null) {
      return PodSuccessScreen(
        job: _submitted!,
        onNearby: () => Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst),
        onDetails: () => Navigator.of(context).pop(true),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.podTitle),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
              AppSpacing.iconLg + MediaQuery.textScalerOf(context).scale(AppSpacing.iconAction)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.driverScreen,
              AppSpacing.none,
              AppSpacing.driverScreen,
              AppSpacing.sm,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.stepOf('${_step + 1}', '3'), style: theme.textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xs),
              LinearProgressIndicator(
                  value: (_step + 1) / 3,
                  minHeight: AppSpacing.progress,
                  backgroundColor: AppColors.greenTint),
            ]),
          ),
        ),
      ),
      // The step's action sits at the foot of the screen, the way the request
      // flow pins its own: inside the card it floated in the middle of the page
      // with an empty field under it.
      // WideActionBar, not a WidePage: a bar must not hold an expanding widget.
      // A Center in here takes the whole window, and the Scaffold then hands the
      // body and the app bar zero height - the screen paints as one button on
      // white. The bar sizes itself to the action and pins to the form column.
      bottomNavigationBar: _step != 1
          ? null
          : WideActionBar(
              child: PrimaryActionButton(
                // "Continue" said nothing about what comes next; the signature is
                // the last thing this flow asks for.
                label: l10n.podContinueToSignature,
                icon: Icons.arrow_forward_rounded,
                onPressed: _photos.length < AppLimits.minConditionPhotos && !_photosWaived
                    ? null
                    : () => setState(() {
                          _step = 2;
                          _error = null;
                        }),
              ),
            ),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) {
          // A form: one column of inputs on the grid, the action pinned under it.
          return WidePage(
            padding: EdgeInsets.zero,
            child: WideColumn(
            child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.driverScreen,
              AppSpacing.md,
              AppSpacing.driverScreen,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              if (_step == 0) ...<Widget>[
                _PreflightCard(
                  hasCondition: job.hasCondition,
                  hasFix: _hasFix,
                  busy: _busy,
                  onOpenSettings: () => ref.read(locationServiceProvider).openSettings(),
                  onCaptureCondition: (bool gallery) =>
                      _captureCondition(fromGallery: gallery),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (_queued) ...<Widget>[
                _Notice(text: _notice ?? l10n.podOfflineQueued, tone: AppColors.warning),
                const SizedBox(height: AppSpacing.md),
              ],
              if (_step == 0) ...<Widget>[
                SectionCard(
                  title: l10n.podOtpTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(l10n.podOtpBody, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.md),
                      // Four boxes, one input behind them. The length comes from
                      // AppLimits.deliveryDigits, which is the server's four, and
                      // from nowhere else.
                      OtpBoxes(
                        controller: _code,
                        focusNode: _codeFocus,
                        length: AppLimits.deliveryDigits,
                        hasError: _otpError,
                        inputFormatters: <TextInputFormatter>[
                          // A driver whose keyboard is in Arabic types ٤٨٢٧, which
                          // digitsOnly drops on the floor: the field stayed empty
                          // and the button never lit.
                          const _NormaliseDigits(),
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (String value) => setState(() => _otpError = false),
                        onSubmitted: (_) => _verifyCode(),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.podOtpHint,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PrimaryActionButton(
                        label: l10n.podOtpVerify,
                        // The password glyph draws three asterisks, which read as a
                        // masked code on the button itself.
                        icon: Icons.check_rounded,
                        busy: _busy,
                        // Solid green is a promise that the tap will do something:
                        // with two digits in the box there is nothing to verify.
                        onPressed: _busy || _code.text.trim().length < AppLimits.deliveryDigits
                            ? null
                            : _verifyCode,
                      ),
                    ],
                  ),
                ),
              ],
              if (_step == 1) ...<Widget>[
                // The code is done; it stops being a field and becomes a state.
                // A green word alone read like a heading, so the tick and the
                // tint carry it and the driver can stop looking at the box.
                if (_otpOk)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: AppColors.greenTint,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.check_circle_rounded,
                              size: 18, color: AppColors.success),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              l10n.podOtpOk,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SectionCard(
                  title: l10n.podPhotosTitle,
                  trailing: Text(
                    l10n.conditionPhotoRule('${_photos.length}'),
                    style: theme.textTheme.bodySmall,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(l10n.podPhotosBody, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.xs),
                      // The real rule, in the words a driver would use: two is
                      // the floor and four is the ceiling, both from AppLimits.
                      // The counter says where he is, this says what is enough.
                      Text(
                        l10n.podPhotosRule,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      // Four slots have to sit on one row at 414 wide, so the
                      // tile size comes from the width the card actually has.
                      LayoutBuilder(
                        builder: (BuildContext context, BoxConstraints box) {
                          const int slots = AppLimits.photos;
                          final double size =
                              (box.maxWidth - AppSpacing.xs * (slots - 1)) / slots;
                          return Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              for (final String path in _photos)
                                PhotoTile(
                                  path: path,
                                  size: size,
                                  onRemove: () => setState(() => _photos.remove(path)),
                                ),
                              if (_photos.length < AppLimits.photos)
                                AddPhotoTile(
                                  label: l10n.addPhoto,
                                  size: size,
                                  onTap: _addPhoto,
                                ),
                            ],
                          );
                        },
                      ),
                      // The second path, always visible: a driver whose camera is
                      // denied or busy should not have to discover the gallery by
                      // failing at the camera first.
                      if (_photos.isEmpty && !_photosWaived)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _confirmPhotoWaiver,
                            icon: const Icon(Icons.no_photography_outlined),
                            label: Text(l10n.podWaivePhotos),
                          ),
                        ),
                      if (_photosWaived)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: _Notice(
                              text: l10n.podWaivedNotice, tone: AppColors.warning),
                        ),
                      if (_photos.length < AppLimits.photos)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _addFromGallery,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(l10n.podPhotoFromGallery),
                          ),
                        ),
                      const Divider(height: AppSpacing.md),
                      // Three lines that make the next photo better. They are the
                      // only thing this step can teach, and they cost the space a
                      // row of empty squares used to waste.
                      Text(
                        l10n.podPhotoTipsTitle,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final (IconData icon, String tip) in <(IconData, String)>[
                        (Icons.crop_free_rounded, l10n.podPhotoTip1),
                        (Icons.light_mode_outlined, l10n.podPhotoTip2),
                        (Icons.location_on_outlined, l10n.podPhotoTip3),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(icon, size: 16, color: AppColors.inkMuted),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(tip,
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: AppColors.inkMuted)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (_step == 2) ...<Widget>[
                TextButton.icon(
                    onPressed: _busy || _queued
                        ? null
                        : () => setState(() {
                              _step = 1;
                              _error = null;
                            }),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(l10n.podReviewPhotos)),
                // What this step is waiting for, in one glance, before the pen.
                // Every line is read off real state - the verified code, the
                // photos on the phone, the signature strokes, the collection row
                // the server holds - so a tick is never a promise the submit
                // will not keep.
                SectionCard(
                  title: l10n.podReviewTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _CheckRow(done: _otpOk, text: l10n.podCheckCode),
                      _CheckRow(
                        done: _photos.length >= AppLimits.minConditionPhotos ||
                            _photosWaived,
                        text: l10n.podCheckPhotos,
                      ),
                      _CheckRow(done: _signed, text: l10n.podCheckSignature),
                      if (job.isCashOnDelivery)
                        _CheckRow(done: job.cash != null, text: l10n.podCheckCash),
                    ],
                  ),
                ),
                if (job.isCashOnDelivery)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: _CashCard(
                      amount: MoneyFormat.egp(job.total, arabic: l10n.isArabic),
                      collected: job.cash != null,
                      busy: _cashBusy,
                      onCollect: _cashBusy ? null : () => _recordCash(job),
                      onProblem: _cashBusy ? null : () => _reportCashProblem(job),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: SectionCard(
                  title: l10n.podSignatureTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_recipientPng == null) ...<Widget>[
                        // One signature, on the recipient's own screen. There used
                        // to be a pad here as well, so the same signature could be
                        // drawn twice and only one of them was ever sent - the
                        // driver's, or the recipient's, depending on which screen
                        // was used last. The phone changes hands instead, which is
                        // also the only way the person signing is the person
                        // receiving.
                        Text(
                          l10n.podSignatureBody,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        // The receiver is the one signing, and the screen used to
                        // ask for a stroke without saying what it agrees to. That
                        // belongs above the button, where he reads it before the pen.
                        Text(
                          l10n.podAgreement(
                              job.receiverName ?? l10n.podReceiverFallback),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        PrimaryActionButton(
                          label: l10n.podHandOver,
                          icon: Icons.front_hand_outlined,
                          tone: ActionTone.primary,
                          height: AppSpacing.actionTall,
                          onPressed: _busy ? null : () => _handOver(job),
                        ),
                      ] else
                        Row(
                          children: <Widget>[
                            const Icon(Icons.check_circle_rounded,
                                size: 18, color: AppColors.success),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    l10n.podSignatureRecorded,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    l10n.podReturnPhone,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _recipientPng = null),
                              child: Text(l10n.podSignatureRetake),
                            ),
                          ],
                        ),
                      const SizedBox(height: AppSpacing.md),
                      PrimaryActionButton(
                        label: l10n.podSubmit,
                        icon: Icons.verified_rounded,
                        busy: _busy,
                        height: AppSpacing.actionTall,
                        onPressed: _busy ||
                                _queued ||
                                _submitting ||
                                !_signed ||
                                (job.isCashOnDelivery && job.cash == null)
                            ? null
                            : () => _confirmAndSubmit(job),
                      ),
                      // A greyed button with no reason reads as a broken button.
                      // The reason is one line, and it goes where the finger is.
                      if (!_signed ||
                          (job.isCashOnDelivery && job.cash == null))
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            (job.isCashOnDelivery && job.cash == null)
                                ? l10n.podCashRequired
                                : l10n.podSignFirst,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                            ),
                          ),
                        ),
                      // A refusal has to go somewhere. There is no driver dispute
                      // route in the API (disputes are the shipper's and ops'), so
                      // this does not pretend to file one: it puts the driver on
                      // the phone with the person who can decide.
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: _busy ? null : () => _problemSheet(job),
                          icon: const Icon(Icons.report_problem_outlined),
                          label: Text(l10n.podProblem),
                        ),
                      ),
                      if (_distanceMeters != null && _distanceMeters! <= _geofenceMeters)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            l10n.podGeofenceOk,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                  ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _Notice(text: _error!, tone: AppColors.danger),
              ],
            ],
            ),
            ),
          );
        },
      ),
    );
  }
}

/// One line of the delivery checklist: a tick for done, a ring for still owed.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.done, required this.text});

  final bool done;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 18,
            color: done ? AppColors.success : AppColors.inkMuted,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: done ? AppColors.ink : AppColors.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The money at the door, on its own. It used to be half a sentence inside the
/// signature card, where it read as background instead of as something the
/// driver has to do before he can close the job.
class _CashCard extends StatelessWidget {
  const _CashCard({
    required this.amount,
    required this.collected,
    required this.busy,
    required this.onCollect,
    required this.onProblem,
  });

  final String amount;
  final bool collected;
  final bool busy;
  final VoidCallback? onCollect;
  final VoidCallback? onProblem;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      title: l10n.podCashDueTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.payments_outlined, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
              Text(
                amount,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            collected ? l10n.podCashDone : l10n.podCashDueBody,
            style: theme.textTheme.bodySmall?.copyWith(
              color: collected ? AppColors.success : AppColors.inkMuted,
            ),
          ),
          if (!collected) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              onPressed: onCollect,
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.cashCollectedAction),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onProblem,
                icon: const Icon(Icons.report_problem_outlined),
                label: Text(l10n.cashProblemAction),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.tone});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tone == AppColors.danger ? AppColors.dangerTint : AppColors.warningTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: tone),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tone),
      ),
    );
  }
}

/// A photo slot the driver has not filled yet.
/// What this job needs before it can be closed, shown before anything can fail.
class _PreflightCard extends StatelessWidget {
  const _PreflightCard({
    required this.hasCondition,
    required this.hasFix,
    required this.busy,
    required this.onOpenSettings,
    required this.onCaptureCondition,
  });

  final bool hasCondition;
  final bool? hasFix;
  final bool busy;
  final VoidCallback onOpenSettings;
  final void Function(bool fromGallery) onCaptureCondition;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    Widget row(String label, Widget trailing) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.micro),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              trailing,
            ],
          ),
        );

    Widget state(bool ok, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                size: AppSpacing.iconSm,
                color: ok ? AppColors.success : AppColors.danger),
            const SizedBox(width: AppSpacing.micro),
            Text(text,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: ok ? AppColors.success : AppColors.danger)),
          ],
        );

    return SectionCard(
      title: l10n.preflightTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // A photo not taken yet is a step left, not a fault: neutral ink and
          // the action beside it. Red here told a driver he had failed before he
          // had done anything.
          row(
            l10n.preflightCondition,
            hasCondition
                ? state(true, l10n.preflightReady)
                : Text(l10n.preflightMissing,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
          // A named gap needs a way out of it: this takes the photos now, at the
          // door, which the policy allows and the server accepts as a late capture.
          if (!hasCondition)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Wrap(
                spacing: AppSpacing.xs,
                children: <Widget>[
                  TextButton.icon(
                    onPressed: busy ? null : () => onCaptureCondition(false),
                    icon: const Icon(Icons.photo_camera_rounded, size: AppSpacing.iconSm),
                    label: Text(l10n.conditionAddPhoto),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => onCaptureCondition(true),
                    icon: const Icon(Icons.photo_library_outlined, size: AppSpacing.iconSm),
                    label: Text(l10n.podPhotoFromGallery),
                  ),
                ],
              ),
            ),
          row(
            l10n.preflightLocation,
            hasFix == null
                ? Text(l10n.preflightChecking, style: theme.textTheme.bodySmall)
                : hasFix!
                    ? state(true, l10n.preflightOk)
                    : TextButton(
                        onPressed: onOpenSettings,
                        child: Text(l10n.openLocationSettings),
                      ),
          ),
          row(
            l10n.preflightCode,
            Text(l10n.preflightCodeHint, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// Arabic-Indic and Persian digits to Latin, before anything filters on digits.
class _NormaliseDigits extends TextInputFormatter {
  const _NormaliseDigits();

  static const String _arabic = '٠١٢٣٤٥٦٧٨٩';
  static const String _persian = '۰۱۲۳۴۵۶۷۸۹';

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final StringBuffer out = StringBuffer();
    for (final int rune in newValue.text.runes) {
      final String ch = String.fromCharCode(rune);
      final int arabic = _arabic.indexOf(ch);
      final int persian = _persian.indexOf(ch);
      if (arabic >= 0) {
        out.write(arabic);
      } else if (persian >= 0) {
        out.write(persian);
      } else {
        out.write(ch);
      }
    }
    final String text = out.toString();
    return newValue.copyWith(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
