import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/models/job.dart';
import '../../../data/state/jobs_controller.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/primary_action_button.dart';
import '../tracking_screen.dart';
import 'step_confirm.dart';
import 'step_price.dart';
import 'step_what.dart';
import 'step_where.dart';
import 'step_when.dart';

/// The five-step request flow: what, from where, to where, when, then the
/// price. The customer answers in that order because that is the order they
/// think in; the vehicle is chosen by the estimator, never asked for.
class RequestFlowScreen extends ConsumerStatefulWidget {
  const RequestFlowScreen({super.key});

  @override
  ConsumerState<RequestFlowScreen> createState() => _RequestFlowScreenState();
}

class _RequestFlowScreenState extends ConsumerState<RequestFlowScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(requestFlowProvider.notifier).reset();
    });
  }

  String _title(AppLocalizations l10n, int step) {
    switch (step) {
      case 0:
        return l10n.stepWhat;
      case 1:
        return l10n.stepWhere;
      case 2:
        return l10n.stepWhen;
      case 3:
        return l10n.stepPrice;
      default:
        return l10n.stepConfirm;
    }
  }

  bool _canAdvance(RequestDraft draft) {
    switch (draft.step) {
      case 0:
        return draft.hasItems;
      case 1:
        return draft.hasZones && draft.hasAddresses;
      case 2:
        return draft.hasSchedule;
      case 3:
        return draft.quote != null && !draft.quoteBusy;
      default:
        return draft.hasReceiver && !draft.bookingBusy;
    }
  }

  Future<void> _advance(RequestDraft draft) async {
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    if (draft.step < 4) {
      controller.next();
      return;
    }
    final Job? job = await controller.book();
    if (!mounted) {
      return;
    }
    if (job == null) {
      return;
    }
    controller.reset();
    ref.read(shipperJobsProvider.notifier).refresh();
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => TrackingScreen(jobId: job.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: l10n.back,
          onPressed: () {
            if (draft.step == 0) {
              Navigator.of(context).pop();
            } else {
              controller.back();
            }
          },
        ),
        title: Text(_title(l10n, draft.step)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(30),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      l10n.stepOf('${draft.step + 1}', '${RequestDraft.stepCount}'),
                      style: theme.textTheme.bodySmall,
                    ),
                    const Spacer(),
                    Text(
                      _title(l10n, draft.step),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (draft.step + 1) / RequestDraft.stepCount,
                    minHeight: 5,
                    backgroundColor: AppColors.divider,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deepGreen),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: switch (draft.step) {
                  0 => const StepWhat(),
                  1 => const StepWhere(),
                  2 => const StepWhen(),
                  3 => const StepPrice(),
                  _ => const StepConfirm(),
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.sm,
                AppSpacing.screen,
                AppSpacing.md,
              ),
              decoration: const BoxDecoration(
                color: AppColors.offWhite,
                border: Border(top: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (draft.quoteError != null && draft.step == 3) ...<Widget>[
                    Text(
                      draft.quoteError!,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  if (draft.bookingError != null && draft.step == 4) ...<Widget>[
                    Text(
                      draft.bookingError!,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  PrimaryActionButton(
                    label: draft.step == 4 ? l10n.confirmBooking : l10n.continueLabel,
                    icon: draft.step == 4 ? Icons.check_rounded : Icons.arrow_forward_rounded,
                    busy: draft.quoteBusy || draft.bookingBusy,
                    height: 56,
                    onPressed: _canAdvance(draft) ? () => _advance(draft) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
