import 'package:movzi_app/core/material.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/wide_page.dart';

/// The delivery, once it is recorded. It says what happened, what is still
/// pending, and what the driver actually got - all of it from the job the server
/// returned, so nothing here is a number the screen made up.
class PodSuccessScreen extends StatelessWidget {
  const PodSuccessScreen({
    required this.job,
    required this.onNearby,
    required this.onDetails,
    super.key,
  });

  final Job job;
  final VoidCallback onNearby;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    String egp(int amount) => MoneyFormat.egp(amount, arabic: l10n.isArabic);
    return Scaffold(
      body: SafeArea(
        child: WidePage(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.driverScreen,
              AppSpacing.xl,
              AppSpacing.driverScreen,
              AppSpacing.lg,
            ),
            children: <Widget>[
              const Icon(Icons.check_circle_rounded,
                  size: 64, color: AppColors.success),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.podSuccessTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
              ),
              const SizedBox(height: AppSpacing.xxs),
              // The job is delivered; the customer has not confirmed yet, and the
              // screen must not call it settled when it is not.
              Text(
                l10n.podSuccessPending,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              const SizedBox(height: AppSpacing.lg),
              SectionCard(
                child: Column(
                  children: <Widget>[
                    _SummaryRow(
                      label: l10n.podSuccessRef,
                      value: job.shortRef,
                    ),
                    if (job.isCashOnDelivery)
                      _SummaryRow(
                        label: l10n.podSuccessCash,
                        value: egp(job.total),
                      ),
                    _SummaryRow(
                      label: l10n.podSuccessEarnings,
                      value: job.driverPayout == null ? '—' : egp(job.driverPayout!),
                    ),
                    _SummaryRow(
                      label: l10n.podSuccessCommission,
                      value: job.commission == null ? '—' : egp(job.commission!),
                    ),
                  ],
                ),
              ),
              if (job.driverPayout == null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    l10n.podSuccessNoEarnings,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryActionButton(
                label: l10n.podSuccessNearby,
                icon: Icons.explore_outlined,
                height: AppSpacing.actionTall,
                onPressed: onNearby,
              ),
              const SizedBox(height: AppSpacing.xs),
              // The secondary sits directly under the primary, so it has to be
              // the same height and the same label weight: a Material outlined
              // button beside the shared one reads as a smaller control.
              PrimaryActionButton(
                label: l10n.podSuccessDetails,
                tone: ActionTone.outline,
                height: AppSpacing.actionTall,
                onPressed: onDetails,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the receipt: a label and the server's own number.
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

