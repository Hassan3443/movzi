import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/primary_action_button.dart';
import '../shared/job_card.dart';
import '../shared/section_card.dart';
import '../shared/responsive_sheet.dart';

/// The class the way a driver reads it: V1 is «ربع نقل» to everyone who books
/// one, and a reviewer should not have to hold a code table in his head.
String _className(String code) {
  for (final VehicleClassInfo info in VehicleCatalog.all) {
    if (info.code == code) return info.arabicName;
  }
  return code;
}

/// The reviewer's surface: the drivers who are waiting, and the two decisions
/// that end the wait.
///
/// Every route behind this screen is gated to `ops` and `admin` on the server,
/// so a shipper who signs in here sees an empty queue rather than anyone's
/// papers. The screen adds no rule of its own.
class OpsShell extends ConsumerStatefulWidget {
  const OpsShell({super.key});

  @override
  ConsumerState<OpsShell> createState() => _OpsShellState();
}

class _OpsShellState extends ConsumerState<OpsShell> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() => setState(() {}));
  late Future<List<KycSubmission>> _queue;
  late Future<List<DisputeRow>> _disputes;
  late Future<List<ReturnRow>> _returns;
  bool _busy = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _queue = ref.read(opsRepositoryProvider).kycQueue();
    _disputes = ref.read(opsRepositoryProvider).disputes();
    _returns = ref.read(opsRepositoryProvider).returns();
  }

  void _reload() {
    setState(() {
      _queue = ref.read(opsRepositoryProvider).kycQueue();
      _disputes = ref.read(opsRepositoryProvider).disputes();
      _returns = ref.read(opsRepositoryProvider).returns();
    });
  }

  Future<void> _act(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      _reload();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    // Two queues on one screen: the drivers waiting to be checked, and the
    // moves somebody says went wrong. Both are work waiting on the same person,
    // so they are two tabs rather than two apps.
    // The heading follows the tab: a page titled «طلبات السائقين» over the
    // returns list tells the person reading it the wrong thing about what is
    // on screen.
    return Scaffold(
      appBar: AppBar(
          title: Text(<String>[l.opsQueueTitle, l.opsTabDisputes, l.opsTabReturns][_tabs.index]),
          actions: <Widget>[
            IconButton(
              onPressed: _reload,
              tooltip: l.refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: PreferredSize(
            // Room for the tab bar's own height: without it the indicator is
            // drawn at the boundary and the lower half of it is cut off.
            preferredSize: const Size.fromHeight(52),
            child: TabBar(
            controller: _tabs,
            // At 320 the three labels do not fit and the last one was clipped at
            // the screen edge; a scrollable bar keeps every tab reachable.
            isScrollable: MediaQuery.sizeOf(context).width < 420,
            tabAlignment: MediaQuery.sizeOf(context).width < 420
                ? TabAlignment.start
                : TabAlignment.fill,
            tabs: <Widget>[
              Tab(text: l.opsTabKyc),
              Tab(text: l.opsTabDisputes),
              // A return is what a dispute is usually about, so it sits beside
              // them rather than in a report: the goods are with a driver until
              // he takes them back, and someone has to see that.
              Tab(text: l.opsTabReturns),
            ],
          ),
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: <Widget>[
            _kycTab(context, l, theme),
            _disputesTab(context, l, theme),
            _returnsTab(context, l, theme),
          ],
        ),
    );
  }

  /// The driver queue: who is waiting, and how long he has been waiting.
  Widget _kycTab(BuildContext context, AppLocalizations l, ThemeData theme) {
    return FutureBuilder<List<KycSubmission>>(
        future: _queue,
        builder: (BuildContext context, AsyncSnapshot<List<KycSubmission>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
          if (snapshot.hasError) {
            return ErrorView(
              message: errorMessage(context, snapshot.error!),
              onRetry: _reload,
            );
          }
          final List<KycSubmission> queue = snapshot.data ?? const <KycSubmission>[];
          if (queue.isEmpty) {
            // A bare sentence left the reviewer with nothing to do: the queue
            // fills from outside the app, so the only move is to ask it again.
            return EmptyView(
              title: l.opsEmpty,
              body: l.opsEmptyBody,
              icon: Icons.inbox_rounded,
              action: OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh_rounded, size: AppSpacing.iconMd),
                label: Text(l.opsRefresh),
              ),
            );
          }
          // Headers, because four columns of values do not say what they are.
          final bool wideQueue = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
          final Widget rows = ListView.separated(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              wideQueue ? AppSpacing.xs : AppSpacing.screen,
              AppSpacing.screen,
              AppSpacing.screen,
            ),
            itemCount: queue.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final KycSubmission entry = queue[index];
              return SectionCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                onTap: _busy
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => OpsReviewScreen(
                              submission: entry,
                              busy: () => _busy,
                              onApprove: (List<String> reviewedPapers) => _act(
                                () => ref.read(opsRepositoryProvider).approve(
                                      entry.driverId,
                                      reviewedPapers: reviewedPapers,
                                    ),
                                l.opsApprovedToast,
                              ),
                              onReject: (String reason, String? paper) => _act(
                                () => ref
                                    .read(opsRepositoryProvider)
                                    .reject(entry.driverId, reason, paper: paper),
                                l.opsRejectedToast,
                              ),
                            ),
                          ),
                        ),
                // Four facts, four columns. Stretched across a desktop window the
                // name sat at one edge and the date at the other with nothing
                // between them, and the eye had to travel the width of the screen
                // to pair a driver with the day he applied.
                child: MediaQuery.sizeOf(context).width >= AppBreakpoints.wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(entry.name, style: theme.textTheme.titleMedium),
                                Text(isolateLtr(entry.phone),
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: AppColors.inkMuted)),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(_className(entry.vehicleCode),
                                    style: theme.textTheme.bodyMedium),
                                Text(isolateLtr(entry.plate),
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: AppColors.inkMuted)),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              CairoDate.dateTime(entry.submittedAt, arabic: l.isArabic),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              l.opsStatusPending,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(children: <Widget>[
                            Expanded(child: Text(entry.name, style: theme.textTheme.titleMedium)),
                            Text(CairoDate.dayOrDate(entry.submittedAt, arabic: l.isArabic),
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.inkMuted)),
                          ]),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            '${isolateLtr(entry.phone)} · ${isolateLtr(entry.plate)} · ${_className(entry.vehicleCode)}',
                            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                          ),
                        ],
                      ),
              );
            },
          );
          if (!wideQueue) return rows;
          final TextStyle headerStyle = theme.textTheme.labelSmall!.copyWith(
            color: AppColors.inkMuted,
            fontWeight: FontWeight.w700,
          );
          Widget head(String text, int flex) =>
              Expanded(flex: flex, child: Text(text, style: headerStyle));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen + AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.screen + AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(children: <Widget>[
                  head(l.opsColName, 4),
                  head(l.opsColVehicle, 3),
                  head(l.opsColSubmitted, 3),
                  head(l.opsColState, 2),
                ]),
              ),
              Expanded(child: rows),
            ],
          );
        },
      );
  }

  /// The disputes queue. The shipper's own sentence is the headline, because it
  /// is the only account of what went wrong that ops has; the photos he
  /// attached sit under it, and the decision closes it with words both sides
  /// will read.
  Widget _disputesTab(BuildContext context, AppLocalizations l, ThemeData theme) {
    return FutureBuilder<List<DisputeRow>>(
      future: _disputes,
      builder: (BuildContext context, AsyncSnapshot<List<DisputeRow>> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
        if (snapshot.hasError) {
          return ErrorView(
            message: errorMessage(context, snapshot.error!),
            onRetry: _reload,
          );
        }
        final List<DisputeRow> rows = snapshot.data ?? const <DisputeRow>[];
        if (rows.isEmpty) {
          return EmptyView(
            title: l.opsDisputesEmpty,
            body: l.opsDisputesEmptyBody,
            icon: Icons.report_gmailerrorred_rounded,
            action: OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: AppSpacing.iconMd),
              label: Text(l.opsRefresh),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.screen),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (BuildContext context, int index) {
            final DisputeRow row = rows[index];
            // The card used to be titled with the route, or with the word
            // «الشكاوى» when the route was missing: a reader scanning the queue
            // could not tell two disputes apart without opening both. The title
            // is now the move and the first words of the complaint, which is
            // what the reviewer is deciding about.
            final String moveRef = MoveRef.shortRef(row.jobId).toUpperCase();
            // A short title: the move and what kind of complaint it is. The
            // sentence itself needs room, and a card edge is not room - it was
            // cut mid-word and then printed again in full one tap away.
            final String kind = row.stars != null
                ? l.opsDisputeKindRating('${row.stars}')
                : l.opsDisputeKindShipment;
            return SectionCard(
              title: l.opsDisputeCardTitle(moveRef, kind),
              trailing: Text(
                row.open ? l.opsDisputeOpen : l.opsDisputeResolved,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: row.open ? AppColors.danger : AppColors.inkMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // The reason is the card's title now, so the card does not print
                  // it a second time under a label. The untruncated sentence is one
                  // tap away, in the review sheet.
                  const SizedBox(height: AppSpacing.micro),
                  Text(
                    row.reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  // The money is Arabic and the names are Latin. In one run the
                  // direction flipped mid-line and the amount landed between two
                  // names that read as one phrase. Money on its own line, each
                  // name in its own isolated run.
                  Text(
                    l.opsDisputeAmount(MoneyFormat.egp(row.amount, arabic: l.isArabic)),
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                  if (row.shipper != null || row.driver != null)
                    Text(
                      <String>[
                        if (row.shipper != null) isolateLtr(row.shipper!),
                        if (row.driver != null) isolateLtr(row.driver!),
                      ].join('  ·  '),
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  if (row.photos.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(l.opsDisputePhotos, style: theme.textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.micro),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        for (final String photo in row.photos)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            child: Image.network(
                              ref.read(apiClientProvider).resolveMediaUrl(photo),
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                              errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
                                  Container(
                                width: 96,
                                height: 96,
                                color: AppColors.greenTint,
                                child: const Icon(Icons.photo_outlined,
                                    color: AppColors.inkMuted),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (!row.open && row.note != null && row.note!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(row.note!, style: theme.textTheme.bodySmall),
                  ],
                  if (row.open) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      // Reading the complaint and deciding it are two steps. The
                      // button used to open the decision dialog on its own, so a
                      // reviewer met four outcome chips before re-reading what
                      // the shipper actually said.
                      child: PrimaryActionButton(
                        label: l.opsDisputeReview,
                        height: AppSpacing.driverTouch,
                        onPressed: _busy ? null : () => _review(context, l, row),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// The complaint, read on its own, with the decision one tap further on.
  Future<void> _review(BuildContext context, AppLocalizations l, DisputeRow row) async {
    final bool? decide = await showSheet<bool>(
      context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheet) {
        final TextTheme text = Theme.of(sheet).textTheme;
        return SafeArea(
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
                Text(l.opsDisputeReviewTitle(MoveRef.shortRef(row.jobId).toUpperCase()),
                    style: text.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(l.opsDisputeReasonLabel, style: text.bodySmall),
                Text(row.reason, style: text.bodyMedium, textDirection: TextDirection.rtl),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l.opsDisputeAmount(MoneyFormat.egp(row.amount, arabic: l.isArabic)),
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                if (row.shipper != null || row.driver != null)
                  Text(
                    <String>[
                      if (row.shipper != null) isolateLtr(row.shipper!),
                      if (row.driver != null) isolateLtr(row.driver!),
                    ].join('  ·  '),
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                if (row.photos.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(l.opsDisputePhotos, style: text.bodySmall),
                  const SizedBox(height: AppSpacing.micro),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final String photo in row.photos)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          child: _PaperThumb(
                            url: ref.read(apiClientProvider).resolveMediaUrl(photo),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                PrimaryActionButton(
                  label: l.opsDisputeResolve,
                  icon: Icons.gavel_rounded,
                  onPressed: () => Navigator.of(sheet).pop(true),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: () => Navigator.of(sheet).pop(false),
                  child: Text(l.close),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (decide != true) return;
    if (!context.mounted) return;
    await _resolve(context, l, row);
  }

  Future<void> _resolve(BuildContext context, AppLocalizations l, DisputeRow row) async {
    final (String, String)? answer = await showDialog<(String, String)>(
      context: context,
      builder: (BuildContext context) => _ResolveDisputeDialog(jobId: row.jobId),
    );
    if (answer == null) return;
    await _act(
      () => ref
          .read(opsRepositoryProvider)
          .resolveDispute(row.jobId, outcome: answer.$1, note: answer.$2),
      l.opsDisputeResolveToast,
    );
  }
}

/// The decision on a dispute: what was decided, and the sentence both sides
/// read. Nothing is picked for the reviewer, and the note is required - the
/// outcome alone would be the same dead end the shipper was stuck in.
extension _ReturnsTab on _OpsShellState {
  Widget _returnsTab(BuildContext context, AppLocalizations l, ThemeData theme) {
    return FutureBuilder<List<ReturnRow>>(
      future: _returns,
      builder: (BuildContext context, AsyncSnapshot<List<ReturnRow>> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const LoadingView();
        if (snapshot.hasError) {
          return ErrorView(message: errorMessage(context, snapshot.error!), onRetry: _reload);
        }
        final List<ReturnRow> rows = snapshot.data ?? const <ReturnRow>[];
        if (rows.isEmpty) {
          return EmptyView(title: l.opsReturnsEmpty, body: l.opsReturnsEmpty);
        }
        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (BuildContext context, int index) {
            final ReturnRow row = rows[index];
            return SectionCard(
              title: row.pickupAddress ?? row.id,
              trailing: MoveRef(id: row.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  DetailRow(label: l.driverLabel, value: row.driverName ?? l.payUnknown),
                  DetailRow(
                    // The money is the driver's, and the person reading this is
                    // not him: «مستحقاتك» told the ops user it was his own.
                    label: l.opsDriverShare,
                    value: row.payout == null
                        ? l.payUnknown
                        : MoneyFormat.egp(row.payout!, arabic: l.isArabic),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(children: <Widget>[
                    Icon(
                      row.isBack ? Icons.check_circle_rounded : Icons.local_shipping_rounded,
                      size: AppSpacing.iconSm,
                      color: row.isBack ? AppColors.success : AppColors.danger,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        row.isBack
                            ? l.opsReturnBack
                            : l.opsReturnOut,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: row.isBack ? AppColors.success : AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ResolveDisputeDialog extends StatefulWidget {
  const _ResolveDisputeDialog({required this.jobId});

  final String jobId;

  @override
  State<_ResolveDisputeDialog> createState() => _ResolveDisputeDialogState();
}

class _ResolveDisputeDialogState extends State<_ResolveDisputeDialog> {
  final TextEditingController _note = TextEditingController();
  String? _outcome;

  @override
  void initState() {
    super.initState();
    _note.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final bool ready = _outcome != null && _note.text.trim().length >= 3;
    final List<(String, String)> options = <(String, String)>[
      ('upheld_shipper', l.opsOutcomeShipper),
      ('upheld_driver', l.opsOutcomeDriver),
      ('split', l.opsOutcomeSplit),
      ('no_action', l.opsOutcomeNone),
    ];
    return AlertDialog(
      title: Text(l.opsDisputeResolve),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l.opsDisputePickOutcome, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final (String code, String label) in options)
                    ChoiceChip(
                      label: Text(label),
                      selected: _outcome == code,
                      onSelected: (_) => setState(() => _outcome = code),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _note,
                minLines: 2,
                maxLines: 4,
                maxLength: 600,
                decoration: InputDecoration(hintText: l.opsDisputeOutcomeHint),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: ready ? () => Navigator.of(context).pop((_outcome!, _note.text.trim())) : null,
          child: Text(l.confirm),
        ),
      ],
    );
  }
}

/// One driver's papers, and the two buttons.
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
  /// The papers whose image never loaded on this screen. Approving is not allowed
  /// while one is in here: a paper nobody could open is a paper nobody reviewed. The
  /// audit's page 11 finding was the opposite - "approve anyway" let a reviewer sign
  /// off a document he had never seen. The tile now offers the retry instead, and a
  /// paper that genuinely cannot be read is rejected with its reason.
  final Set<String> _unseen = <String>{};

  /// Which papers are in the clear, keyed by the label the screen shows. Sent with
  /// the approval as the reviewer's statement of what he looked at.
  final Set<String> _seen = <String>{};

  /// Bumped to make every tile fetch its image again, for the retry that replaces
  /// "approve anyway".
  int _fetchRound = 0;

  void _retryPapers() {
    setState(() {
      _unseen.clear();
      _fetchRound++;
    });
  }

  void _paperLoaded(String label, bool ok) {
    // The image builders run on every rebuild, so a state change here has to be
    // a real change or the rebuild it causes calls straight back into it.
    if (ok != _unseen.contains(label)) {
      return;
    }
    // And they run during layout, where a setState throws: the change lands on
    // the frame after.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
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
      // Not a question any more: the reviewer retries the fetch, or rejects the
      // paper with a reason. Nothing here can approve a paper nobody opened.
      announceError(context, l.opsApproveUnseen(_unseen.first));
      return;
    }
    await widget.onApprove(_seen.toList(growable: false));
  }

  Future<void> _reject(BuildContext context, ThemeData theme) async {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController();
    // Which paper the reason is about. The reviewer has just looked at them, so
    // he is the one who knows; picking none marks the submission as a whole.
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
              content: Column(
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
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.cancel),
                ),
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
    final List<(String, String?)> papers = <(String, String?)>[
      (l.docIdFront, widget.submission.documents['idFront']),
      (l.docIdBack, widget.submission.documents['idBack']),
      (l.docLicence, widget.submission.documents['licence']),
      (l.docRegistration, widget.submission.documents['vehicleRegistration']),
      (l.docVehiclePhoto, widget.submission.documents['vehiclePhoto']),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.submission.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The name is in the bar above; the card starts with the facts
                // the bar does not carry.
                Text(isolateLtr(widget.submission.phone), style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                Text('${l.opsPlate}: ${isolateLtr(widget.submission.plate)} · ${l.opsClass}: ${_className(widget.submission.vehicleCode)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
                Text('${l.opsSubmitted}: ${CairoDate.dateTime(widget.submission.submittedAt, arabic: l.isArabic)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l.opsDocuments,
            child: Column(
              children: <Widget>[
                for (final (String label, String? path) in papers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                        if (path == null)
                          Text('—', style: theme.textTheme.bodySmall)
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
                              // A broken-image glyph says the file is bad. Most
                              // of the time the file is fine and the fetch was
                              // not, so the tile says what happened and offers
                              // the retry instead of accusing the paper.
                              child: _PaperThumb(
                              url: '$origin$path',
                              fetchRound: _fetchRound,
                              onLoaded: (bool ok) => _paperLoaded(label, ok),
                            ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (_unseen.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            // The one action left when a paper will not load: fetch it again. It is
            // where "approve anyway" used to be.
            OutlinedButton.icon(
              onPressed: _retryPapers,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l.retry),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(l.opsPaperUnavailableBody, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(children: <Widget>[
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: widget.busy() ? null : () => _reject(context, theme),
                child: Text(l.opsReject),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton(
                // Blocked while a paper is unread, not merely warned about.
                onPressed: widget.busy() || _unseen.isNotEmpty ? null : () => _approve(context),
                child: Text(l.opsApprove),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// One paper as a thumbnail, with its own failure state and a retry.
class _PaperThumb extends StatefulWidget {
  const _PaperThumb({required this.url, this.onLoaded, this.fetchRound = 0});

  final String url;

  /// Changes when the reviewer asks for the papers to be fetched again.
  final int fetchRound;

  /// Reports whether the image made it. The review screen needs to know which
  /// papers the reviewer has actually seen before it lets him approve.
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
          if (frame != null) {
            widget.onLoaded?.call(true);
          }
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
                  // The tile is a fixed 88x64, so the sentence has to fit inside
                  // it at any text scale: it takes what room is left and clips
                  // rather than painting over the tile's edge. The tile as a
                  // whole is the retry tap, and the viewer says the rest.
                  Flexible(
                    child: Text(
                      l.opsPaperUnavailable,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      // Two short lines at the tile's own size: the default
                      // label size wraps this sentence to a third line, which
                      // the 64-point tile cannot hold.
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

/// One paper, full size. A failed fetch here used to paint an empty page with
/// nothing on it, which a reviewer can read as "the paper is blank" - the one
/// reading that ends a driver's application for no reason.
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
                  Text(
                    l.opsPaperUnavailableBody,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _attempt++),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.retry),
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
