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
    // Cairo, not the device: see the note on the slot grid below.
    final DateTime nowCairo = CairoDate.toCairo(DateTime.now());
    final DateTime selectedCairo =
        draft.scheduledAt == null ? nowCairo : CairoDate.toCairo(draft.scheduledAt!);
    final int selectedDayOffset = DateTime.utc(
            selectedCairo.year, selectedCairo.month, selectedCairo.day)
        .difference(DateTime.utc(nowCairo.year, nowCairo.month, nowCairo.day))
        .inDays;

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
          // Choosing "scheduled" switches the step into scheduled mode and lets
          // the day and hour grid below choose the time. It used to open a native
          // date picker and then a native time picker, which between them knew
          // nothing about which hours of today had already gone - the one
          // question this screen exists to answer.
          onTap: () {
            final DateTime now = DateTime.now();
            final DateTime day = draft.scheduledAt ?? now;
            final int hour = draft.scheduledAt?.hour ?? AppLimits.defaultHour;
            DateTime chosen = DateTime(day.year, day.month, day.day, hour);
            if (!chosen.isAfter(now)) {
              chosen = DateTime(now.year, now.month, now.day, now.hour + 1);
            }
            controller.setScheduledAt(chosen);
          },
        ),
        // The two days the customer actually books, then a grid of the hours in
        // them. The native picker only knew "some time in the next fortnight",
        // which hid the one thing that matters on this screen: which hours are
        // still bookable today. Past hours stay visible, struck through and
        // unpressable with the reason, because a missing 4pm reads as a bug and
        // a struck-through 4pm reads as a fact.
        //
        // Everything here is Cairo wall-clock, not device-local: the service runs
        // in Egypt, the driver works in Egypt, and a customer booking from a phone
        // set to another zone must still see the hours the driver can serve.
        if (!draft.scheduledNow) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(l10n.slotsTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final (String label, int dayOffset) in <(String, int)>[
                (l10n.dayToday, 0),
                (l10n.dayTomorrow, 1),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: selectedDayOffset == dayOffset,
                  onSelected: (_) {
                    final DateTime day = nowCairo.add(Duration(days: dayOffset));
                    final int hour = dayOffset == 0
                        ? (nowCairo.hour + 1).clamp(8, 20)
                        : AppLimits.defaultHour;
                    controller.setScheduledAt(
                        _cairoWallToInstant(day.year, day.month, day.day, hour));
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.calendar_month_rounded, size: AppSpacing.iconSm),
                label: Text(l10n.pickDate),
                onPressed: () async {
                  final DateTime initial =
                      selectedDayOffset < 0 ? nowCairo : selectedCairo;
                  final DateTime? date = await showDatePicker(
                    context: context,
                    initialDate: DateTime(initial.year, initial.month, initial.day),
                    firstDate: DateTime(nowCairo.year, nowCairo.month, nowCairo.day),
                    lastDate: DateTime(nowCairo.year, nowCairo.month, nowCairo.day)
                        .add(AppLimits.schedulingWindow),
                    helpText: l10n.pickDate,
                    cancelText: l10n.cancel,
                    confirmText: l10n.confirm,
                  );
                  if (date == null) {
                    return;
                  }
                  controller.setScheduledAt(_cairoWallToInstant(
                      date.year, date.month, date.day, selectedCairo.hour));
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (int hour = 8; hour <= 20; hour++)
                _SlotChip(
                  label: _hourLabel(hour, l10n.isArabic),
                  selected: selectedCairo.hour == hour &&
                      selectedCairo.minute < 60 &&
                      _sameCairoDay(selectedCairo, nowCairo, selectedDayOffset),
                  past: !_cairoWallToInstant(selectedCairo.year, selectedCairo.month,
                          selectedCairo.day, hour)
                      .isAfter(DateTime.now()),
                  pastHint: l10n.slotPastHint,
                  onTap: () => controller.setScheduledAt(_cairoWallToInstant(
                      selectedCairo.year, selectedCairo.month, selectedCairo.day, hour)),
                ),
            ],
          ),
        ],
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

/// A Cairo wall-clock date and hour as the UTC instant the API wants. The offset
/// depends on the instant (Egypt runs summer time), so it is resolved at the
/// candidate instant rather than assumed.
DateTime _cairoWallToInstant(int year, int month, int day, int hour) {
  final DateTime naive = DateTime.utc(year, month, day, hour);
  final int firstGuess = CairoDate.offsetHoursAt(naive);
  final DateTime candidate = naive.subtract(Duration(hours: firstGuess));
  final int settled = CairoDate.offsetHoursAt(candidate);
  return naive.subtract(Duration(hours: settled));
}

/// True when the selected Cairo day is [dayOffset] days from today.
bool _sameCairoDay(DateTime selected, DateTime today, int dayOffset) {
  final DateTime day = today.add(Duration(days: dayOffset));
  return selected.year == day.year && selected.month == day.month && selected.day == day.day;
}

/// 14 -> "2 م", 9 -> "9 ص", the way a Cairene reads a clock.
String _hourLabel(int hour, bool arabic) {
  final int h12 = hour % 12 == 0 ? 12 : hour % 12;
  if (arabic) {
    return '$h12 ${hour < 12 ? 'ص' : 'م'}';
  }
  return '$h12 ${hour < 12 ? 'AM' : 'PM'}';
}

/// One bookable hour. A past hour is not removed: it is shown, struck through
/// and unpressable, so the grid keeps its shape through the day.
class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.selected,
    required this.past,
    required this.pastHint,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool past;
  final String pastHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Tooltip(
      message: past ? pastHint : '',
      child: ChoiceChip(
        label: Text(
          label,
          style: past
              ? theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.inkMuted,
                  decoration: TextDecoration.lineThrough,
                )
              : null,
        ),
        selected: selected && !past,
        onSelected: past ? null : (_) => onTap(),
      ),
    );
  }
}
