import 'dart:io';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/vehicle_classes.dart';
import '../../../core/plates.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/driver_profile.dart';
import '../../../data/state/driver_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/photo_picker.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/section_card.dart';
import '../../shared/wide_page.dart';

/// Driver onboarding: five papers, a vehicle class and a plate.
///
/// The screen is also the status screen. Before submission it is a form;
/// while the review is open it is a waiting room with no controls to press;
/// if the papers were rejected it is the form again with the reason.
class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({required this.profile, super.key});

  final DriverProfile profile;

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  String? _idFront;
  String? _idBack;
  String? _licence;
  String? _registration;
  String? _vehiclePhoto;
  // Nothing is chosen until the driver chooses: a pre-selected class is the app
  // answering a question only he can answer.
  String? _vehicleCode;
  final TextEditingController _plate = TextEditingController();
  bool _busy = false;
  String? _error;

  /// True when a driver under review opens the papers to redo one.
  bool _editing = false;

  /// Papers already accepted on the server, carried over rather than re-shot.
  final Set<String> _kept = <String>{};

  /// 0 identity, 1 vehicle, 2 review - the three stages the page asks for.
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _vehicleCode = widget.profile.vehicleCode;
    _plate.text = widget.profile.plate ?? '';
    // The accepted papers come back with the profile, so a retake does not make
    // him upload four good documents again. A rejected or pending paper is left
    // empty: that is the one he has to shoot.
    final Map<String, String> urls = widget.profile.paperUrls;
    final Map<String, KycPaperState> states = widget.profile.papers;
    for (final String key in urls.keys) {
      if (states[key]?.isApproved ?? true) _kept.add(key);
    }
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  // The gallery leads on this screen: nobody photographs an ID card live at a
  // counter, they pick the picture they already took. The camera is still one
  // tap away, once, under the grid - not a button on each of the five papers.
  /// Camera or gallery, asked every time. The tile used to open the gallery
  /// directly, which is the wrong answer for a driver standing at his car being
  /// told to photograph his registration: the camera was one screen away and
  /// nothing said so.
  Future<void> _capture(void Function(String path) assign) async {
    final bool? camera = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheet) {
        final AppLocalizations l10n = AppLocalizations.of(sheet);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // The guidance sits before the camera opens, which is the only
              // moment it can change the photo. A frame drawn over the viewfinder
              // would need a custom camera plugin; this is the honest version.
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l10n.kycFrameGuide, style: Theme.of(sheet).textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(
                      l10n.kycReflectionGuide,
                      style: Theme.of(sheet)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(l10n.kycOpenCamera),
                onTap: () => Navigator.of(sheet).pop(true),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l10n.kycFromGallery),
                onTap: () => Navigator.of(sheet).pop(false),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
    if (camera == null || !mounted) return;
    const PhotoPicker picker = PhotoPicker();
    bool fromCamera = camera;
    while (true) {
      final String? path =
          fromCamera ? await picker.pickFromCamera() : await picker.pickFromGallery();
      if (!mounted) return;
      if (path == null) {
        // A denied camera used to be silence, and an empty tile reads as a broken
        // app rather than a permission the driver can grant.
        await showCaptureFailure(context);
        return;
      }
      // The look before it counts: full size, zoomable, and the choice to take it
      // again. A blurred ID used to reach the server and be refused days later.
      final CaptureDecision decision = await showCapturePreview(context, path: path);
      if (!mounted) return;
      if (decision == CaptureDecision.use) {
        setState(() => assign(path));
        return;
      }
      if (decision == CaptureDecision.cancel) return;
      fromCamera = true;
    }
  }

  /// Straight to the camera, for the retake control: a driver who is told his
  /// photo is unclear is already holding the phone up.
  Future<void> _retake(void Function(String path) assign) async {
    const PhotoPicker picker = PhotoPicker();
    final String? path = await picker.pickFromCamera();
    if (path == null || !mounted) return;
    setState(() => assign(path));
  }

  /// The photo he just took, full screen. The thumbnail on the tile is 56 points
  /// across, which is not enough to see whether the ID number is legible.
  void _view(String path) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialog) => Dialog.fullscreen(
        backgroundColor: AppColors.ink,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.file(File(path), fit: BoxFit.contain),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: IconButton(
                  onPressed: () => Navigator.of(dialog).pop(),
                  icon: const Icon(Icons.close_rounded, color: AppColors.surface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The paper the camera control fills: the first one still missing a photo.
  void Function(String path)? get _firstEmptyPaper {
    if (_idFront == null) return (String path) => _idFront = path;
    if (_idBack == null) return (String path) => _idBack = path;
    if (_licence == null) return (String path) => _licence = path;
    if (_registration == null) return (String path) => _registration = path;
    if (_vehiclePhoto == null) return (String path) => _vehiclePhoto = path;
    return null;
  }

  /// The single list of what blocks the submit. The button and the line beside
  /// it both read it, so they cannot disagree: a requirement that holds the
  /// button down is always named on screen, and the line is empty only when the
  /// button is live.
  List<String> _missingPapers(AppLocalizations l10n) {
    return <String>[
      if (_idFront == null && !_kept.contains('id_front')) l10n.kycIdFront,
      if (_idBack == null && !_kept.contains('id_back')) l10n.kycIdBack,
      if (_licence == null && !_kept.contains('licence')) l10n.kycLicence,
      if (_registration == null && !_kept.contains('vehicle_registration'))
        l10n.kycVehicleRegistration,
      if (_vehiclePhoto == null && !_kept.contains('vehicle_photo')) l10n.kycVehiclePhoto,
      if (_vehicleCode == null) l10n.kycVehicleClass,
      if (_plate.text.trim().isEmpty || !isValidPlate(_plate.text)) l10n.kycPlate,
    ];
  }

  bool _complete(AppLocalizations l10n) => _missingPapers(l10n).isEmpty;

  /// The bar's job is the consequence, not the count: how many papers are left
  /// is already on the counter above the list, and saying it three times on one
  /// screen is noise a driver has to read past.
  String _remainingLine(AppLocalizations l10n) =>
      _complete(l10n) ? l10n.kycReadyToSend : l10n.kycBarIncomplete;

  /// What is missing in one stage. The footer names the stage's own gaps while he
  /// is in it, and the whole list on the review step.
  List<String> _missingInStage(AppLocalizations l10n, int step) {
    final List<String> identity = <String>[
      if (_idFront == null && !_kept.contains('id_front')) l10n.kycIdFront,
      if (_idBack == null && !_kept.contains('id_back')) l10n.kycIdBack,
      if (_licence == null && !_kept.contains('licence')) l10n.kycLicence,
    ];
    final List<String> vehicle = <String>[
      if (_registration == null && !_kept.contains('vehicle_registration'))
        l10n.kycVehicleRegistration,
      if (_vehiclePhoto == null && !_kept.contains('vehicle_photo')) l10n.kycVehiclePhoto,
      if (_vehicleCode == null) l10n.kycVehicleClass,
      if (_plate.text.trim().isEmpty || !isValidPlate(_plate.text)) l10n.kycPlate,
    ];
    switch (step) {
      case 0:
        return identity;
      case 1:
        return vehicle;
      default:
        return _missingPapers(l10n);
    }
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_complete(l10n)) {
      setState(() => _error = l10n.kycAllRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final bool ok = await ref.read(driverProfileProvider.notifier).submitKyc(
          idFrontPath: _idFront,
          idBackPath: _idBack,
          licencePath: _licence,
          registrationPath: _registration,
          vehiclePhotoPath: _vehiclePhoto,
          vehicleCode: _vehicleCode!,
          plate: _plate.text.trim(),
        );
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (!ok) {
        _error = AppLocalizations.of(context).errServer;
      }
    });
  }




  /// The one photo this stage is waiting for, when a photo is all it is waiting
  /// for. The action bar uses it so the button in that state is the fix rather
  /// than a greyed «التالي»: being told what is missing and given nothing to do
  /// about it is the dead end this page kept having.
  String? _onlyMissingPaper() {
    final List<String> gaps = <String>[
      if (_step == 0) ...<String>[
        if (_idFront == null && !_kept.contains('id_front')) 'idFront',
        if (_idBack == null && !_kept.contains('id_back')) 'idBack',
        if (_licence == null && !_kept.contains('licence')) 'licence',
      ] else ...<String>[
        if (_registration == null && !_kept.contains('vehicle_registration')) 'vehicleRegistration',
        if (_vehiclePhoto == null && !_kept.contains('vehicle_photo')) 'vehiclePhoto',
      ],
    ];
    if (gaps.length != 1) return null;
    // A stage can also be waiting on a field (class, plate) that no photo fills.
    final bool fieldMissing = _step == 1 &&
        (_vehicleCode == null || _plate.text.trim().isEmpty || !isValidPlate(_plate.text));
    return fieldMissing ? null : gaps.single;
  }

  void Function(String path) _assignerFor(String key) {
    switch (key) {
      case 'idFront':
        return (String path) => _idFront = path;
      case 'idBack':
        return (String path) => _idBack = path;
      case 'licence':
        return (String path) => _licence = path;
      case 'vehicleRegistration':
        return (String path) => _registration = path;
      default:
        return (String path) => _vehiclePhoto = path;
    }
  }

  String _paperLabel(AppLocalizations l10n, String key) {
    switch (key) {
      case 'idFront':
        return l10n.kycIdFront;
      case 'idBack':
        return l10n.kycIdBack;
      case 'licence':
        return l10n.kycLicence;
      case 'vehicleRegistration':
        return l10n.kycVehicleRegistration;
      default:
        return l10n.kycVehiclePhoto;
    }
  }

  /// A paper already accepted on the server counts as present in the review
  /// stage, and its thumbnail comes from the server path, made absolute.
  bool _paperPresent(DriverProfile profile, String formKey, String? localPath) =>
      localPath != null ||
      profile.papers.containsKey(kPaperWireKeys[formKey] ?? formKey) ||
      profile.papers.containsKey(formKey);

  // No thumbnail of a paper kept on the server: /uploads answers 401, which is
  // right for an ID document, and an <img> cannot carry the session token. A
  // preview needs an authenticated image fetch, not a URL in an Image widget.

  /// One line of the review stage: what will be sent, and a way back to the
  /// stage that owns it. Reviewing a list you cannot correct from is a dead end
  /// on the last step before sending.
  Widget _reviewRow(
    AppLocalizations l10n,
    String label,
    bool ok,
    int stage,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.micro),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Text(
            ok ? l10n.preflightOk : l10n.preflightMissing,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: ok ? AppColors.deepGreen : AppColors.danger,
                ),
          ),
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            onPressed: () => setState(() => _step = stage),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, AppSpacing.md),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(l10n.editPapers),
          ),
        ],
      ),
    );
  }

  /// «عدّل» on one rejected paper goes to that paper's step, not to the top of
  /// the form. A driver whose licence was rejected should not have to walk past
  /// four other papers to reach it.
  void _editPaper(String key) {
    const Map<String, int> stepOfPaper = <String, int>{
      'id_front': 0,
      'id_back': 0,
      'licence': 0,
      'vehicle_registration': 1,
      'vehicle_photo': 1,
    };
    setState(() {
      _editing = true;
      _step = stepOfPaper[key] ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final DriverProfile profile = widget.profile;
    // Papers kept from an accepted submission count too: the counter and the
    // tiles have to agree, or «0 من 5» sits above four papers marked on file.
    final int count = <String?>[_idFront, _idBack, _licence, _registration, _vehiclePhoto]
            .whereType<String>()
            .length +
        _kept.length;

    if (profile.kycStatus == KycStatus.submitted && !_editing) {
      return _StatusScaffold(
        onRetryPaper: _editPaper,
        icon: Icons.hourglass_top_rounded,
        tint: AppColors.warningTint,
        color: AppColors.warning,
        title: l10n.kycPendingTitle,
        body: l10n.kycPendingBody,
        papers: profile.papers,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.kycTitle),
        actions: <Widget>[
          IconButton(
            onPressed: () => ref.read(driverProfileProvider.notifier).load(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
        ],
      ),
      // The action is pinned at the foot rather than at the end of a list the
      // driver has to scroll to find, the same rule and the same width as POD.
      bottomNavigationBar: WideActionBar(
        columnWidth: 760,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            // What is left, counted, in neutral ink. The list of names in red used
            // to be here from the moment the page opened, which tells a driver he
            // has already done something wrong before he has touched anything.
            // Red is for a submission that failed, and that message is above.
            if (_error == null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  _remainingLine(l10n),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _complete(l10n) ? AppColors.success : AppColors.inkMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            if (_step < 2)
              // One stage at a time. While one photo is all that stands in the
              // way, the button takes the photo; otherwise «التالي» opens only
              // when the stage's own papers are there.
              if (_onlyMissingPaper() != null)
                PrimaryActionButton(
                  label: (l10n.isArabic ? 'صوّر ' : 'Capture ') +
                      _paperLabel(l10n, _onlyMissingPaper()!),
                  icon: Icons.photo_camera_outlined,
                  onPressed: () => _capture(_assignerFor(_onlyMissingPaper()!)),
                )
              else
                PrimaryActionButton(
                  label: l10n.kycNext,
                  // Forward, so it points the way the layout reads: Material's
                  // arrow icons mirror themselves, and arrow_back in an RTL page
                  // points right - backwards.
                  icon: Icons.arrow_forward_rounded,
                  onPressed: _missingInStage(l10n, _step).isEmpty
                      ? () => setState(() => _step += 1)
                      : null,
                )
            else
              Row(
                children: <Widget>[
                  TextButton(
                    onPressed: () => setState(() => _step -= 1),
                    child: Text(l10n.kycBack),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: PrimaryActionButton(
                      label: l10n.kycSubmit,
                      icon: Icons.upload_rounded,
                      busy: _busy,
                      onPressed: _busy || !_complete(l10n) ? null : _submit,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      body: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
        // A form: one column of cards on the grid. At a wide window the five
        // papers sit two to a row instead of stretching across the whole shell.
        final double width = constraints.maxWidth;
        final bool wide = width > AppBreakpoints.wide;
        final double columnWidth = wide ? 760 : width;
        // The column sits on the shell's leading edge, not centred: the bar
        // below it pins to the same edge, so the two share an edge.
        final double side = wide && width > AppWide.shell
            ? (width - AppWide.shell) / 2
            : AppSpacing.driverScreen;
        final double other = wide ? width - side - columnWidth : side;
        final double itemWidth = wide ? (columnWidth - AppSpacing.md) / 2 : columnWidth;
        return ListView(
        padding: EdgeInsetsDirectional.only(
            // The pinned footer's height is reserved at the end of the list as
            // well as by the Scaffold, so the last card can always be scrolled
            // clear of the bar instead of stopping under it.
            start: side,
            end: other < 0 ? 0 : other,
            top: AppSpacing.md,
            bottom: AppSpacing.xxl + 96),
        children: <Widget>[
          Text(l10n.onboardingTitle, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xxs),
          // What the page is for. It used to repeat the document count, which
          // the counter below already states, and the bar stated it a third time.
          Text(l10n.kycPurpose, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.lg),
          if (profile.kycStatus == KycStatus.rejected) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.dangerTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.kycRejectedTitle,
                    style: theme.textTheme.titleSmall?.copyWith(color: AppColors.danger),
                  ),
                  const SizedBox(height: AppSpacing.micro),
                  Text(
                    l10n.kycRejectedBody,
                    style: theme.textTheme.bodySmall,
                  ),
                  // The reviewer's own sentence, not a generic one: he typed it
                  // for this driver, and a rejection he cannot read is a wall.
                  if ((profile.kycReason ?? '').trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      profile.kycReason!.trim(),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.danger, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
          ],
          // No second welcome here: the page already opens with «اشتغل مع موڤزي»
          // and one supporting line, and a repeat of both read as a rendering
          // fault rather than a greeting.
          const SizedBox(height: AppSpacing.sm),
          _StageRow(step: _step),
          const SizedBox(height: AppSpacing.sm),
          // A slash between two numbers bidi-reorders in Arabic ("5 / 0" for
          // 0 of 5), so the ratio is written with the word between them.
          Text(
              '${l10n.documentsReady} · '
              '${l10n.isArabic ? '$count من ${AppLimits.documents}' : '$count of ${AppLimits.documents}'}',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(
              value: count / AppLimits.documents,
              minHeight: AppSpacing.progress,
              backgroundColor: AppColors.greenTint),
          const SizedBox(height: AppSpacing.md),
          // The five papers are a checklist, not a page each: at a wide window
          // they read two to a row and stay the width of the form column.
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
            if (_step == 0)
            SizedBox(
              width: itemWidth,
              child: SectionCard(
                title: l10n.kycIdFront,
                onTap: () => _capture((String path) => _idFront = path),
                child: _PaperRow(
                  state: widget.profile.papers['id_front'],
                  kept: _kept.contains('id_front'),
                  path: _idFront,
                  hint: l10n.kycCaptureHint,
                  retake: l10n.kycRetake,
                  onTap: () => _capture((String path) => _idFront = path),
                  onRetake: () => _retake((String path) => _idFront = path),
                  onView: _idFront == null ? null : () => _view(_idFront!),
                  onDelete: _idFront == null ? null : () => setState(() => _idFront = null),
                ),
              ),
            ),
            if (_step == 0)
            SizedBox(
              width: itemWidth,
              child: SectionCard(
                title: l10n.kycIdBack,
                onTap: () => _capture((String path) => _idBack = path),
                child: _PaperRow(
                  state: widget.profile.papers['id_back'],
                  kept: _kept.contains('id_back'),
                  path: _idBack,
                  hint: l10n.kycCaptureHint,
                  retake: l10n.kycRetake,
                  onTap: () => _capture((String path) => _idBack = path),
                  onRetake: () => _retake((String path) => _idBack = path),
                  onView: _idBack == null ? null : () => _view(_idBack!),
                  onDelete: _idBack == null ? null : () => setState(() => _idBack = null),
                ),
              ),
            ),
            if (_step == 0)
            SizedBox(
              width: itemWidth,
              child: SectionCard(
                title: l10n.kycLicence,
                onTap: () => _capture((String path) => _licence = path),
                child: _PaperRow(
                  state: widget.profile.papers['licence'],
                  kept: _kept.contains('licence'),
                  path: _licence,
                  hint: l10n.kycCaptureHint,
                  retake: l10n.kycRetake,
                  onTap: () => _capture((String path) => _licence = path),
                  onRetake: () => _retake((String path) => _licence = path),
                  onView: _licence == null ? null : () => _view(_licence!),
                  onDelete: _licence == null ? null : () => setState(() => _licence = null),
                ),
              ),
            ),
            if (_step == 1)
            SizedBox(
              width: itemWidth,
              child: SectionCard(
                title: l10n.kycVehicleRegistration,
                onTap: () => _capture((String path) => _registration = path),
                child: _PaperRow(
                  state: widget.profile.papers['vehicle_registration'],
                  kept: _kept.contains('vehicle_registration'),
                  path: _registration,
                  hint: l10n.kycCaptureHint,
                  retake: l10n.kycRetake,
                  onTap: () => _capture((String path) => _registration = path),
                  onRetake: () => _retake((String path) => _registration = path),
                  onView: _registration == null ? null : () => _view(_registration!),
                  onDelete: _registration == null ? null : () => setState(() => _registration = null),
                ),
              ),
            ),
            if (_step == 1)
            SizedBox(
              width: itemWidth,
              child: SectionCard(
                title: l10n.kycVehiclePhoto,
                onTap: () => _capture((String path) => _vehiclePhoto = path),
                child: _PaperRow(
                  state: widget.profile.papers['vehicle_photo'],
                  kept: _kept.contains('vehicle_photo'),
                  path: _vehiclePhoto,
                  hint: l10n.kycCaptureHint,
                  retake: l10n.kycRetake,
                  onTap: () => _capture((String path) => _vehiclePhoto = path),
                  onRetake: () => _retake((String path) => _vehiclePhoto = path),
                  onView: _vehiclePhoto == null ? null : () => _view(_vehiclePhoto!),
                  onDelete: _vehiclePhoto == null ? null : () => setState(() => _vehiclePhoto = null),
                ),
              ),
            ),
          ],
          ),
          if (_step == 1 && _firstEmptyPaper != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  final void Function(String path)? slot = _firstEmptyPaper;
                  if (slot != null) {
                    _retake(slot);
                  }
                },
                icon: const Icon(Icons.photo_camera_rounded),
                label: Text(l10n.takePhotoWithCamera),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (_step == 1)
          SectionCard(
            title: l10n.kycVehicleClass,
            // The dot sits with its label, not at the far edge of the row: the
            // eye should not have to cross a screen of white to pair a radio with
            // a class. The chosen row carries its own tint and border, so the
            // answer reads before the dot is found.
            child: Column(
              children: <Widget>[
                for (final VehicleClassInfo info in VehicleCatalog.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: InkWell(
                      onTap: () => setState(() => _vehicleCode = info.code),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: _vehicleCode == info.code ? AppColors.greenTint : null,
                          border: Border.all(
                            color: _vehicleCode == info.code
                                ? AppColors.greenMid
                                : AppColors.divider,
                          ),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              _vehicleCode == info.code
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: _vehicleCode == info.code
                                  ? AppColors.deepGreen
                                  : AppColors.inkMuted,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    info.name(arabic: l10n.isArabic),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    l10n.vehicleCapacity(
                                        '${info.payloadKg}', '${info.volumeM3}'),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_step == 1)
          SectionCard(
            title: l10n.kycPlate,
            child: TextField(
              controller: _plate,
              textDirection: TextDirection.rtl,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                hintText: l10n.plateHint,
                labelText: l10n.kycPlate,
                errorText: _plate.text.trim().isEmpty || isValidPlate(_plate.text)
                    ? null
                    : l10n.plateInvalid,
              ),
              onChanged: (String raw) {
                // Arabic-Indic digits and Arabic letters are what drivers type;
                // normalise as he types so what he sees is what we store.
                final String clean = normalisePlate(raw);
                if (clean != raw) {
                  _plate.value = TextEditingValue(
                    text: clean,
                    selection: TextSelection.collapsed(offset: clean.length),
                  );
                }
                setState(() {});
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // The review stage: what he is about to send, and why it is asked for.
          if (_step == 2)
          SectionCard(
            title: l10n.kycReviewTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _reviewRow(l10n, l10n.kycIdFront, _paperPresent(profile, 'idFront', _idFront), 0,
                    ),
                _reviewRow(l10n, l10n.kycIdBack, _paperPresent(profile, 'idBack', _idBack), 0,),
                _reviewRow(l10n, l10n.kycLicence, _paperPresent(profile, 'licence', _licence), 0,),
                _reviewRow(l10n, l10n.kycVehicleRegistration,
                    _paperPresent(profile, 'vehicleRegistration', _registration), 1,),
                _reviewRow(l10n, l10n.kycVehiclePhoto,
                    _paperPresent(profile, 'vehiclePhoto', _vehiclePhoto), 1,),
                _reviewRow(
                  l10n,
                  l10n.kycVehicleClass,
                  _vehicleCode != null,
                  1,
                ),
                _reviewRow(l10n, l10n.kycPlate, _plate.text.trim().isNotEmpty, 1),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.kycReviewNote,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
        ],
        );
      }),
    );
  }
}

class _PaperRow extends StatelessWidget {
  const _PaperRow({
    required this.path,
    required this.hint,
    required this.retake,
    required this.onTap,
    this.onRetake,
    this.onView,
    this.onDelete,
    this.state,
    this.kept = false,
  });

  /// Straight to the camera, and the two controls that act on a photo already
  /// taken. Null on a tile that cannot offer them.
  final VoidCallback? onRetake;
  final VoidCallback? onView;
  final VoidCallback? onDelete;

  /// A paper already accepted on the server. There is no local file to show, so
  /// the tile says it is kept rather than trying to load a URL as an image: a
  /// broken-image glyph on someone's national ID reads as lost, not as missing.
  final bool kept;

  /// This paper's own state from the submission, when the API sends one.
  final KycPaperState? state;

  final String? path;
  final String hint;
  final String retake;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (path == null && kept) {
      // A kept paper the reviewer rejected is not kept: it is the one he has to
      // retake, and the reason belongs on that row. Green here would send him
      // back with the same unclear photo.
      final KycPaperState? keptState = state;
      final bool rejected = keptState?.isRejected ?? false;
      return Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: rejected ? AppColors.dangerTint : AppColors.successTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(
              rejected ? Icons.error_outline_rounded : Icons.description_outlined,
              color: rejected ? AppColors.danger : AppColors.success,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  rejected
                      ? AppLocalizations.of(context).kycPaperRetake
                      : AppLocalizations.of(context).kycPaperKept,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: rejected ? AppColors.danger : null,
                    fontWeight: rejected ? FontWeight.w500 : null,
                  ),
                ),
                if (rejected && (keptState?.reason ?? '').trim().isNotEmpty)
                  Text(
                    keptState!.reason!.trim(),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    if (path == null) {
      final KycPaperState? emptyState = state;
      final bool retake = emptyState?.isRejected ?? false;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The tile opens the gallery, so it wears the gallery mark: a camera
          // here promised one thing and did another.
          Icon(
            retake ? Icons.error_outline_rounded : Icons.photo_library_outlined,
            color: retake ? AppColors.danger : AppColors.greenMid,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The reviewer's reason belongs on the paper it is about: the
                // banner at the top says something is wrong, this row says what
                // and which one, in the words the reviewer typed.
                Text(
                  retake ? AppLocalizations.of(context).kycPaperRetake : hint,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: retake ? AppColors.danger : null,
                    fontWeight: retake ? FontWeight.w500 : null,
                  ),
                ),
                if (retake && (emptyState?.reason ?? '').trim().isNotEmpty)
                  Text(
                    emptyState!.reason!.trim(),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final KycPaperState? paper = state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            PhotoTile(path: path!, onTap: onTap),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              paper != null && paper.isRejected
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_rounded,
              color: paper != null && paper.isRejected ? AppColors.danger : AppColors.success,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Text(
                paper != null && paper.isRejected ? l10n.kycRetake : retake,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        // The photo is taken, so the tile stops asking for one and offers what a
        // driver actually wants next: look at it, shoot it again, or drop it.
        Wrap(
          spacing: AppSpacing.xxs,
          children: <Widget>[
            if (onView != null)
              TextButton(onPressed: onView, child: Text(l10n.kycViewPhoto)),
            if (onRetake != null)
              TextButton(onPressed: onRetake, child: Text(l10n.kycReplacePhoto)),
            if (onDelete != null)
              TextButton(
                onPressed: onDelete,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: Text(l10n.kycDeletePhoto),
              ),
          ],
        ),
        if (paper != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.micro),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  paper.isApproved
                      ? l10n.kycPaperApproved
                      : paper.isRejected
                          ? l10n.kycPaperRejected
                          : l10n.kycPaperPending,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: paper.isApproved
                        ? AppColors.success
                        : paper.isRejected
                            ? AppColors.danger
                            : AppColors.inkMuted,
                  ),
                ),
                if (paper.reason != null)
                  Text(paper.reason!,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The three stages, with the one he is in marked. A long form read as one
/// column is why the page asked for stages: he should know how much is left.
class _StageRow extends StatelessWidget {
  const _StageRow({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final List<String> names = <String>[
      l10n.kycStageIdentity,
      l10n.kycStageVehicle,
      l10n.kycReviewTitle,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < names.length; i++) ...<Widget>[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                // Centred on the circles rather than on the labels: the line has
                // to join the numbers, and the labels below them are two lines
                // tall in one case and one in another.
                margin: const EdgeInsets.only(top: 15, left: AppSpacing.xs, right: AppSpacing.xs),
                color: i <= step ? AppColors.greenMid : AppColors.greenTint,
              ),
            ),
          SizedBox(
            width: 88,
            child: Column(
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < step
                        ? AppColors.deepGreen
                        : i == step
                            ? AppColors.deepGreen
                            : AppColors.greenTint,
                  ),
                  child: i < step
                      ? const Icon(Icons.check_rounded, size: 18, color: AppColors.surface)
                      : Text(
                          '${i + 1}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: i == step ? AppColors.surface : AppColors.inkMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  names[i],
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: i <= step ? AppColors.deepGreen : AppColors.inkMuted,
                    fontWeight: i == step ? FontWeight.w700 : null,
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

/// The wire name of a paper, in the driver's words.
String _paperLabel(AppLocalizations l10n, String key) {
  switch (key) {
    case 'id_front':
      return l10n.kycIdFront;
    case 'id_back':
      return l10n.kycIdBack;
    case 'licence':
      return l10n.kycLicence;
    case 'vehicle_registration':
      return l10n.kycVehicleRegistration;
    case 'vehicle_photo':
      return l10n.kycVehiclePhoto;
    default:
      return key;
  }
}

class _StatusScaffold extends ConsumerWidget {
  const _StatusScaffold({
    required this.icon,
    required this.tint,
    required this.color,
    required this.title,
    required this.body,
    this.papers = const <String, KycPaperState>{},
    this.onRetryPaper,
  });

  final IconData icon;
  final Color tint;
  final Color color;
  final String title;
  final String body;
  /// Each paper's own state, when the API sends one.
  final Map<String, KycPaperState> papers;

  /// Opens the papers for a retake, from the row that says one is needed.
  final void Function(String key)? onRetryPaper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: AppSpacing.document,
                  height: AppSpacing.document,
                  decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                  child: Icon(icon, size: AppSpacing.documentIcon, color: color),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.xs),
                Text(body, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                if (papers.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  SectionCard(
                    title: l10n.kycReviewTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final MapEntry<String, KycPaperState> e in papers.entries)
                          if (e.value.isRejected)
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(_paperLabel(l10n, e.key),
                                          style: theme.textTheme.bodyMedium),
                                      if (e.value.reason != null)
                                        Text(e.value.reason!,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: AppColors.danger)),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: onRetryPaper == null
                                      ? null
                                      : () => onRetryPaper!(e.key),
                                  child: Text(l10n.kycRetake),
                                ),
                              ],
                            )
                          else
                            DetailRow(
                              label: _paperLabel(l10n, e.key),
                              value: e.value.isApproved
                                  ? l10n.kycPaperApproved
                                  : l10n.kycPaperPending,
                            ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.checkStatus),
                    onPressed: () async {
                      final ok = await ref.read(driverProfileProvider.notifier).load();
                      if (!context.mounted) return;
                      if (!ok ||
                          ref.read(driverProfileProvider).valueOrNull?.kycStatus ==
                              KycStatus.submitted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(ok ? l10n.kycPendingTitle : l10n.errNetwork)));
                      }
                    }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
