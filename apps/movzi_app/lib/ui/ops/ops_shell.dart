import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/section_card.dart';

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

class _OpsShellState extends ConsumerState<OpsShell> {
  late Future<List<KycSubmission>> _queue;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _queue = ref.read(opsRepositoryProvider).kycQueue();
  }

  void _reload() {
    setState(() {
      _queue = ref.read(opsRepositoryProvider).kycQueue();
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
    return Scaffold(
      appBar: AppBar(
        title: Text(l.opsQueueTitle),
        actions: <Widget>[
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<List<KycSubmission>>(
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
            return Center(child: Text(l.opsEmpty, style: theme.textTheme.bodyLarge));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.screen),
            itemCount: queue.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final KycSubmission entry = queue[index];
              return SectionCard(
                onTap: _busy
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => OpsReviewScreen(
                              submission: entry,
                              busy: () => _busy,
                              onApprove: () => _act(
                                () => ref.read(opsRepositoryProvider).approve(entry.driverId),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(children: <Widget>[
                      Expanded(child: Text(entry.name, style: theme.textTheme.titleMedium)),
                      Text(CairoDate.dayOrDate(entry.submittedAt, arabic: l.isArabic),
                          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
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
        },
      ),
    );
  }
}

/// One driver's papers, and the two buttons.
class OpsReviewScreen extends ConsumerWidget {
  const OpsReviewScreen({
    required this.submission,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    super.key,
  });

  final KycSubmission submission;
  final bool Function() busy;
  final Future<void> Function() onApprove;
  final Future<void> Function(String reason, String? paper) onReject;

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
    if (answer != null) await onReject(answer.$1, answer.$2);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String origin = ref.watch(apiClientProvider).origin;
    final List<(String, String?)> papers = <(String, String?)>[
      (l.docIdFront, submission.documents['idFront']),
      (l.docIdBack, submission.documents['idBack']),
      (l.docLicence, submission.documents['licence']),
      (l.docRegistration, submission.documents['vehicleRegistration']),
      (l.docVehiclePhoto, submission.documents['vehiclePhoto']),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(submission.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: <Widget>[
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The name is in the bar above; the card starts with the facts
                // the bar does not carry.
                Text(isolateLtr(submission.phone), style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                Text('${l.opsPlate}: ${isolateLtr(submission.plate)} · ${l.opsClass}: ${_className(submission.vehicleCode)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
                Text('${l.opsSubmitted}: ${CairoDate.dateTime(submission.submittedAt, arabic: l.isArabic)}',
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
                                builder: (_) => Scaffold(
                                  appBar: AppBar(title: Text(label)),
                                  body: InteractiveViewer(
                                    child: Center(
                                      child: Image.network('$origin$path'),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                              child: Image.network(
                                '$origin$path',
                                width: 88,
                                height: 64,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.broken_image_rounded),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(children: <Widget>[
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: busy() ? null : () => _reject(context, theme),
                child: Text(l.opsReject),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton(
                onPressed: busy() ? null : () => onApprove(),
                child: Text(l.opsApprove),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
