import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/cairo_date.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/state/request_flow_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/section_card.dart';

/// Step 3: now, or a time the customer picks.
///
/// "Now" is not zero minutes: the driver still has to reach the pickup, so the
/// scheduled instant sent with the quote is twenty minutes out and the copy
/// says so. A customer who needs it later picks a slot, up to two weeks ahead.
class StepWhen extends ConsumerWidget {
  const StepWhen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final RequestDraft draft = ref.watch(requestFlowProvider);
    final RequestFlowController controller = ref.read(requestFlowProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: <Widget>[
        Text(l10n.whenSubtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: AppSpacing.md),
        _ChoiceCard(
          selected: draft.scheduledNow,
          icon: Icons.bolt_rounded,
          title: l10n.whenNow,
          subtitle: l10n.whenNowHint,
          onTap: controller.setScheduleNow,
        ),
        const SizedBox(height: AppSpacing.sm),
        _ChoiceCard(
          selected: !draft.scheduledNow,
          icon: Icons.event_rounded,
          title: l10n.whenScheduled,
          subtitle: l10n.whenScheduledHint,
          onTap: () async {
            final DateTime now = DateTime.now();
            final DateTime initial =
                draft.scheduledAt ?? DateTime(now.year, now.month, now.day, AppLimits.defaultHour);
            final DateTime? date = await showDatePicker(
              context: context,
              initialDate: initial.isBefore(now) ? now : initial,
              firstDate: DateTime(now.year, now.month, now.day),
              lastDate: now.add(AppLimits.schedulingWindow),
              helpText: l10n.pickDate,
              cancelText: l10n.cancel,
              confirmText: l10n.confirm,
            );
            if (date == null || !context.mounted) {
              return;
            }
            final TimeOfDay? time = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(initial),
              helpText: l10n.pickTime,
              cancelText: l10n.cancel,
              confirmText: l10n.confirm,
            );
            if (time == null || !context.mounted) {
              return;
            }
            final DateTime chosen = DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            );
            if (!chosen.isAfter(DateTime.now())) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.futureTime)));
              return;
            }
            controller.setScheduledAt(chosen);
          },
        ),
        if (!draft.scheduledNow && draft.scheduledAt != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            child: Row(
              children: <Widget>[
                const Icon(Icons.schedule_rounded, color: AppColors.deepGreen),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.scheduledFor(
                      CairoDate.dateTime(draft.scheduledAt!, arabic: l10n.isArabic),
                    ),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final DateTime now = DateTime.now();
                    final DateTime? date = await showDatePicker(
                      context: context,
                      initialDate: draft.scheduledAt!.isBefore(now) ? now : draft.scheduledAt!,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: now.add(AppLimits.schedulingWindow),
                      helpText: l10n.pickDate,
                      cancelText: l10n.cancel,
                      confirmText: l10n.confirm,
                    );
                    if (date == null || !context.mounted) {
                      return;
                    }
                    final TimeOfDay? time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(draft.scheduledAt!),
                      helpText: l10n.pickTime,
                      cancelText: l10n.cancel,
                      confirmText: l10n.confirm,
                    );
                    if (time == null || !context.mounted) {
                      return;
                    }
                    final chosen =
                        DateTime(date.year, date.month, date.day, time.hour, time.minute);
                    if (!chosen.isAfter(DateTime.now())) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l10n.futureTime)));
                      return;
                    }
                    controller.setScheduledAt(chosen);
                  },
                  child: Text(l10n.edit),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: selected ? AppColors.limeTint : AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? AppColors.deepGreen : AppColors.divider,
              width: selected ? AppSpacing.micro : AppSpacing.hairline,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: AppSpacing.avatar,
                height: AppSpacing.avatar,
                // The tile stays the same tint in both states: the card already
                // says it is chosen with its lime ground, its border and the
                // check, and a deep-green tile on top of that read as a second,
                // competing selection.
                decoration: BoxDecoration(
                  color: AppColors.greenTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(icon, color: AppColors.deepGreen),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.micro),
                    Text(subtitle,
                        style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted)),
                  ],
                ),
              ),
              if (selected) const Icon(Icons.check_circle_rounded, color: AppColors.deepGreen),
            ],
          ),
        ),
      ),
    );
  }
}
