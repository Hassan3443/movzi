import 'dart:convert';

import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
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
import '../shared/section_card.dart';
import '../shared/signature_pad.dart';
import '../shared/responsive_sheet.dart';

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
  final SignatureController _signature = SignatureController();
  final List<String> _photos = <String>[];
  final GlobalKey _padKey = GlobalKey();

  int _step = 0;

  /// The driver's own statement that this phone cannot take a photo. A device
  /// fault must never trap a delivery; the job records that it was waived.
  bool _photosWaived = false;
  bool _busy = false;
  bool _otpOk = false;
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
    _signature.addListener(_onSignatureChanged);
  }

  /// The pad is a controller, not form state, so the button has to be told when
  /// the first stroke lands. Before this, «أكّد التسليم» looked ready on a blank
  /// pad and answered with an error after the tap.
  void _onSignatureChanged() {
    if (mounted) {
      setState(() {});
    }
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
    _signature.removeListener(_onSignatureChanged);
    _signature.dispose();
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
      _error = ok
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
      // what he can do, so he is not standing at a door with no way forward.
      setState(() => _error = AppLocalizations.of(context).podPhotoUnavailable);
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

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_signature.isSigned) {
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

    final RenderBox? box = _padKey.currentContext?.findRenderObject() as RenderBox?;
    final Size padSize = box?.size ?? AppSpacing.signature;
    final List<int>? png = await _signature.toPng(size: padSize);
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
      Navigator.of(context).pop(true);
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));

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
                label: l10n.continueLabel,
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
                      TextField(
                        controller: _code,
                        focusNode: _codeFocus,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: AppLimits.deliveryDigits,
                        textDirection: TextDirection.ltr,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(AppLimits.deliveryDigits),
                        ],
                        style:
                            theme.textTheme.headlineMedium?.copyWith(letterSpacing: AppSpacing.xs),
                        decoration: InputDecoration(
                          counterText: '',
                          labelText: l10n.podOtpHint,
                          filled: true,
                          isDense: true,
                          // Four digits in a box a third of the card tall read as an
                          // empty field, or as a message composer; the box is only as
                          // tall as its digits now.
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.sm,
                            horizontal: AppSpacing.md,
                          ),
                        ),
                        onChanged: (String value) => setState(() {}),
                        onSubmitted: (_) => _verifyCode(),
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
                if (_otpOk)
                  Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(l10n.podOtpOk,
                          style: theme.textTheme.titleMedium?.copyWith(color: AppColors.success))),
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
                              // The empty slots show how many photos the step wants;
                              // one small tile in a wide card said neither how many
                              // nor where the rest go.
                              for (int i = _photos.length + 1; i < AppLimits.photos; i++)
                                _EmptyPhotoSlot(size: size),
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
                    icon: const Icon(Icons.arrow_back_rounded),
                    label: Text(l10n.podStepPhotos)),
                SectionCard(
                  title: l10n.podSignatureTitle,
                  trailing: TextButton(
                    onPressed: _busy ? null : () => setState(_signature.clear),
                    child: Text(l10n.podSignatureClear),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(l10n.podSignatureBody, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.xs),
                      // The receiver is the one signing, and the screen used to
                      // ask for a stroke without saying what it agrees to or what
                      // it costs. Both facts belong above the pad, where he reads
                      // them before the pen.
                      Text(
                        l10n.podAgreement(job.receiverName ?? l10n.podReceiverFallback),
                        style: theme.textTheme.bodySmall,
                      ),
                      if (job.isCashOnDelivery)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            l10n.podCashToDriver(
                                MoneyFormat.egp(job.total, arabic: l10n.isArabic)),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.podSignatureHint,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SignaturePad(
                        key: _padKey,
                        controller: _signature,
                        height: AppSpacing.mapPreview,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PrimaryActionButton(
                        label: l10n.podSubmit,
                        icon: Icons.verified_rounded,
                        busy: _busy,
                        height: AppSpacing.actionTall,
                        onPressed: _busy || _queued || !_signature.isSigned
                            ? null
                            : _submit,
                      ),
                      // A greyed button with no reason reads as a broken button.
                      // The reason is one line, and it goes where the finger is.
                      if (!_signature.isSigned)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            l10n.podSignFirst,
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
class _EmptyPhotoSlot extends StatelessWidget {
  const _EmptyPhotoSlot({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.greenTint.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.divider),
      ),
    );
  }
}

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
          row(
            l10n.preflightCondition,
            state(hasCondition, hasCondition ? l10n.preflightOk : l10n.preflightMissing),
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
