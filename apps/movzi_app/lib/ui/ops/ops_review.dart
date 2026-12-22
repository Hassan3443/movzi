import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import 'ops_common.dart';

/// One driver's papers, and the two decisions that end his wait.
///
/// The approval is blocked while any paper has not been seen: the audit found a
/// reviewer able to sign off a document whose image never opened, and the fix
/// is not a warning but a different action - fetch it again, or reject that
/// paper with a reason.
class OpsReviewScreen extends ConsumerStatefulWidget {
  const OpsReviewScreen({
    required this.submission,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    super.key,
  });

  final KycSubmission submission;
  final bool Function() busy;

  /// The papers the reviewer actually saw; the server refuses an approval that
  /// leaves one out.
  final Future<void> Function(List<String> reviewedPapers) onApprove;
  final Future<void> Function(String reason, String? paper) onReject;

  @override
  ConsumerState<OpsReviewScreen> createState() => _OpsReviewScreenState();
}

class _OpsReviewScreenState extends ConsumerState<OpsReviewScreen> {
  final Set<String> _unseen = <String>{};
  final Set<String> _seen = <String>{};
  int _fetchRound = 0;

  void _retryPapers() {
    setState(() {
      _unseen.clear();
      _seen.clear();
      _fetchRound++;
    });
  }

  void _paperLoaded(String label, bool ok) {
    if (ok ? _seen.contains(label) : _unseen.contains(label)) return;
    final int round = _fetchRound;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || round != _fetchRound) return;
      setState(() {
        if (ok) {
          _unseen.remove(label);
          _seen.add(label);
        } else {
          _unseen.add(label);
          _seen.remove(label);
        }
      });
    });
  }

  Future<void> _approve(BuildContext context) async {
    final AppLocalizations l = AppLocalizations.of(context);
    if (_unseen.isNotEmpty) {
      announceError(context, l.opsApproveUnseen(_unseen.first));
      return;
    }
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(l.opsApproveDriver),
        content: Text(l.opsApproveConfirmBody(widget.submission.name)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l.opsApprove)),
        ],
      ),
    );
    if (go != true) return;
    if (!mounted || _seen.length != 5 || _unseen.isNotEmpty) return;
    await widget.onApprove(_seen.toList(growable: false));
  }

  Future<void> _reject(BuildContext context, ThemeData theme) async {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController();
    final List<(String, String?)> papers = <(String, String?)>[
      (l.docIdFront, 'idFront'),
      (l.docIdBack, 'idBack'),
      (l.docLicence, 'licence'),
      (l.docRegistration, 'vehicleRegistration'),
      (l.docVehiclePhoto, 'vehiclePhoto'),
    ];
    final (String, String?)? answer = await showDialog<(String, String?)>(
      context: context,
      builder: (BuildContext context) {
        String? error;
        String? paper;
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setState) {
            return AlertDialog(
              title: Text(l.opsRejectTitle),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(l.opsRejectReason),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      maxLines: 3,
                      decoration: InputDecoration(errorText: error),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: <Widget>[
                        for (final String reason in <String>[
                          l.opsReasonBlurry,
                          l.opsReasonExpired,
                          l.opsReasonMismatch,
                          l.opsReasonIncomplete,
                          l.opsReasonPlate,
                        ])
                          ActionChip(
                            label: Text(reason),
                            onPressed: () => setState(() => controller.text = reason),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(l.opsRejectPaper, style: theme.textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.xxs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: <Widget>[
                        ChoiceChip(
                          label: Text(l.opsRejectAllPapers),
                          selected: paper == null,
                          onSelected: (_) => setState(() => paper = null),
                        ),
                        for (final (String label, String? key) in papers)
                          ChoiceChip(
                            label: Text(label),
                            selected: paper == key,
                            onSelected: (_) => setState(() => paper = key),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: () {
                    final String text = controller.text.trim();
                    if (text.length < 3) {
                      setState(() => error = l.opsReasonRequired);
                      announceError(context, l.opsReasonRequired);
                      return;
                    }
                    Navigator.of(context).pop((text, paper));
                  },
                  child: Text(l.opsReject),
                ),
              ],
            );
          },
        );
      },
    );
    if (answer != null) await widget.onReject(answer.$1, answer.$2);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String origin = ref.watch(apiClientProvider).origin;
    final KycSubmission submission = widget.submission;
    final List<(String, String?)> papers = <(String, String?)>[
      (l.docIdFront, submission.documents['idFront']),
      (l.docIdBack, submission.documents['idBack']),
      (l.docLicence, submission.documents['licence']),
      (l.docRegistration, submission.documents['vehicleRegistration']),
      (l.docVehiclePhoto, submission.documents['vehiclePhoto']),
    ];
    final bool decided = submission.status == 'approved' || submission.status == 'rejected';
    // Two columns on a desktop, one on a phone. The reviewer's eye moves between
    // a paper and the facts it has to match, so on a wide screen the papers hold
    // the main column and the facts sit beside them, both in view at once, with
    // the decision at the foot of the side column.
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final Widget header = SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  // The API has no application reference of its own, and the
                  // driver id is what ops actually quotes, so it is labelled as
                  // the driver's reference rather than dressed up as a case
                  // number that does not exist.
                  l.opsDriverReference,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
              ),
              StatusBadge(
                label: _statusLabel(l, submission.status),
                tone: switch (submission.status) {
                  'approved' => StatusTone.success,
                  'rejected' => StatusTone.danger,
                  'submitted' => StatusTone.pending,
                  _ => StatusTone.neutral,
                },
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            isolateLtr(submission.driverId),
            style: theme.textTheme.titleSmall?.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            l.opsSubmittedAt(
                CairoDate.dateTime(submission.submittedAt, arabic: l.isArabic)),
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
      ),
    );

    final Widget driver = SectionCard(
      title: l.opsSectionDriver,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(isolateLtr(submission.phone), style: theme.textTheme.bodyMedium),
          if (submission.reason != null && submission.reason!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(submission.reason!,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger)),
            ),
        ],
      ),
    );

    final Widget vehicle = SectionCard(
      title: l.opsSectionVehicle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DetailRow(
              label: l.opsClass,
              value: opsVehicleName(submission.vehicleCode, arabic: l.isArabic)),
          DetailRow(
            label: l.opsPlate,
            value: submission.plate.trim().isEmpty
                ? l.opsPaperMissing
                : isolateValue(submission.plate),
          ),
        ],
      ),
    );

    final Widget documents = SectionCard(
      title: l.opsDocuments,
      child: Column(
        children: <Widget>[
          for (final (String label, String? path) in papers)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(label, style: theme.textTheme.bodyMedium),
                        Text(
                          _paperState(l, submission, label),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  if (path == null)
                    // A paper the submission never carried is a different fact
                    // from a paper whose image would not open, and it is not a
                    // network error.
                    StatusBadge(
                        label: l.opsPaperMissing, tone: StatusTone.danger, dense: true)
                  else
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _PaperViewer(
                            label: label,
                            url: '$origin$path',
                          ),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        child: _PaperThumb(
                          url: '$origin$path',
                          fetchRound: _fetchRound,
                          onLoaded: (bool ok) => _paperLoaded(switch (label) {
                            _ when label == l.docIdFront => 'idFront',
                            _ when label == l.docIdBack => 'idBack',
                            _ when label == l.docLicence => 'licence',
                            _ when label == l.docRegistration => 'vehicleRegistration',
                            _ => 'vehiclePhoto',
                          }, ok),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );

    final Widget retry = _unseen.isEmpty
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _retryPapers,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l.opsReloadDoc),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(l.opsPaperUnavailableBody, style: theme.textTheme.bodySmall),
            ],
          );

    // What the case is missing, in the reviewer's words. A submission that never
    // carried a paper and a paper that would not open are different problems, but
    // both mean the reviewer is being asked to decide on something he cannot see.
    final List<String> missingPapers = <String>[
      for (final (String label, String? path) in papers)
        if (path == null) label,
    ];
    final bool hasPapers = missingPapers.length < papers.length;
    // A paper the last review sent back, or one still waiting for a verdict, is not a
    // paper that can be approved. The server refuses on all of these now, so the button
    // says the same thing it will say: this is not the moment.
    String? stateKeyOf(String label) => switch (label) {
          _ when label == l.docIdFront => 'idFront',
          _ when label == l.docIdBack => 'idBack',
          _ when label == l.docLicence => 'licence',
          _ when label == l.docRegistration => 'vehicleRegistration',
          _ => 'vehiclePhoto',
        };
    final List<String> unresolvedPapers = <String>[
      for (final (String label, String? path) in papers)
        if (path != null &&
            submission.documentsState[stateKeyOf(label)] != null &&
            submission.documentsState[stateKeyOf(label)] != 'approved')
          label,
    ];
    final int blockingCount = missingPapers.length + unresolvedPapers.length + _unseen.length;
    // The server's rule, on the screen that would break it: every required paper
    // present, readable and reviewed. A submission carrying nothing has nothing to
    // approve, which is the case this button used to offer anyway.
    final bool canApprove = hasPapers && missingPapers.isEmpty &&
        unresolvedPapers.isEmpty && _unseen.isEmpty && _seen.length == papers.length;

    final Widget decision = decided
        ? const SizedBox.shrink()
        : SectionCard(
            title: l.opsDecisionTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (!canApprove) ...<Widget>[
                  if (missingPapers.isNotEmpty)
                    Text(
                      hasPapers
                          ? l.opsMissingPapers(missingPapers.join('، '))
                          : l.opsNoPapers,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: hasPapers ? AppColors.warning : AppColors.danger,
                      ),
                    ),
                  if (unresolvedPapers.isNotEmpty)
                    Text(
                      l.opsMissingPapers(unresolvedPapers.join('، ')),
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
                    ),
                  // The sentence the policy is written in, then the count: a reviewer
                  // who cannot press the button is owed both the rule and how far from
                  // it this application is.
                  Text(
                    l.opsApproveBlocked,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                  ),
                  Text(
                    l.opsApproveBlockedCount('$blockingCount'),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                  const Divider(height: AppSpacing.md),
                ],
                Row(children: <Widget>[
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size(0, 52)),
                onPressed: widget.busy() ? null : () => _reject(context, theme),
                child: Text(l.opsReject),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: widget.busy() || !canApprove ? null : () => _approve(context),
                child: Text(l.opsApprove),
              ),
            ),
                ]),
              ],
            ),
          );

    const EdgeInsets padding = EdgeInsets.fromLTRB(
        AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xl);

    return Scaffold(
      appBar: AppBar(title: Text(submission.name)),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        AppSpacing.screen, AppSpacing.sm, AppSpacing.sm, AppSpacing.xl),
                    children: <Widget>[
                      documents,
                      if (_unseen.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        retry,
                      ],
                    ],
                  ),
                ),
                SizedBox(
                  width: AppSpacing.opsPanel,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        AppSpacing.sm, AppSpacing.sm, AppSpacing.screen, AppSpacing.xl),
                    children: <Widget>[
                      header,
                      const SizedBox(height: AppSpacing.md),
                      driver,
                      const SizedBox(height: AppSpacing.md),
                      vehicle,
                      const SizedBox(height: AppSpacing.lg),
                      decision,
                    ],
                  ),
                ),
              ],
            )
          : ListView(
              padding: padding,
              children: <Widget>[
                header,
                const SizedBox(height: AppSpacing.md),
                driver,
                const SizedBox(height: AppSpacing.md),
                vehicle,
                const SizedBox(height: AppSpacing.md),
                documents,
                if (_unseen.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  retry,
                ],
                const SizedBox(height: AppSpacing.lg),
                decision,
              ],
            ),
    );
  }

  static String _statusLabel(AppLocalizations l, String status) => switch (status) {
        'approved' => l.opsApprovedToast,
        'rejected' => l.opsFilterRejected,
        'submitted' => l.opsFilterPending,
        _ => status,
      };

  static String _paperState(AppLocalizations l, KycSubmission submission, String label) {
    final String? key = switch (label) {
      _ when label == l.docIdFront => 'idFront',
      _ when label == l.docIdBack => 'idBack',
      _ when label == l.docLicence => 'licence',
      _ when label == l.docRegistration => 'vehicleRegistration',
      _ => 'vehiclePhoto',
    };
    final String? state = submission.documentsState[key];
    if (state == null) return '';
    return switch (state) {
      'approved' => l.kycPaperApproved,
      'rejected' => l.kycPaperRejected,
      _ => l.kycPaperPending,
    };
  }
}

/// One paper as a thumbnail, with its own failure state and a retry.
class _PaperThumb extends StatefulWidget {
  const _PaperThumb({required this.url, this.onLoaded, this.fetchRound = 0});

  final String url;
  final int fetchRound;
  final ValueChanged<bool>? onLoaded;

  @override
  State<_PaperThumb> createState() => _PaperThumbState();
}

class _PaperThumbState extends State<_PaperThumb> {
  int _attempt = 0;

  @override
  void didUpdateWidget(covariant _PaperThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fetchRound != widget.fetchRound) _attempt++;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 88,
      height: 64,
      child: Image.network(
        widget.url,
        key: ValueKey<int>(_attempt),
        fit: BoxFit.cover,
        frameBuilder: (BuildContext context, Widget child, int? frame, bool sync) {
          if (frame != null) widget.onLoaded?.call(true);
          return child;
        },
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          widget.onLoaded?.call(false);
          final AppLocalizations l = AppLocalizations.of(context);
          return InkWell(
            onTap: () => setState(() => _attempt++),
            child: Container(
              color: AppColors.greenTint,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.image_not_supported_outlined,
                      size: AppSpacing.iconSm, color: AppColors.inkMuted),
                  Flexible(
                    child: Text(
                      l.opsPaperUnavailable,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.inkMuted,
                            fontSize: 10,
                            height: 1.2,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One paper, full size. A failed fetch here used to paint an empty page, which
/// a reviewer can read as "the paper is blank".
class _PaperViewer extends StatefulWidget {
  const _PaperViewer({required this.label, required this.url});

  final String label;
  final String url;

  @override
  State<_PaperViewer> createState() => _PaperViewerState();
}

class _PaperViewerState extends State<_PaperViewer> {
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.label)),
      body: Image.network(
        widget.url,
        key: ValueKey<int>(_attempt),
        fit: BoxFit.contain,
        loadingBuilder: (BuildContext context, Widget child, ImageChunkEvent? progress) {
          if (progress == null) return InteractiveViewer(child: Center(child: child));
          return const Center(child: CircularProgressIndicator());
        },
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.image_not_supported_outlined,
                      size: AppSpacing.iconLg, color: AppColors.inkMuted),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l.opsPaperUnavailable, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Text(l.opsPaperUnavailableBody,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _attempt++),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.opsReloadDoc),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
