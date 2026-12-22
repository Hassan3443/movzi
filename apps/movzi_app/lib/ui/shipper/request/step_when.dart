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
    final DateTime nowCairo = CairoDate.toCairo(CairoDate.now);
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
        // The next-step bar floats over this list; the last option has to end
        // above it (Hassan, section 12).
        AppSpacing.stickyAction,
      ),
      children: <Widget>[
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
            // Cairo wall-clock, like the grid below. Building these with
            // DateTime(...) from CairoDate.now tied the default slot to the
            // phone's own zone, so a handset set to UTC booked two hours late -
            // and read a stored instant's UTC hour as if it were a Cairo hour.
            final DateTime day = draft.scheduledAt == null
                ? nowCairo
                : CairoDate.toCairo(draft.scheduledAt!);
            final int hour = draft.scheduledAt == null
                ? (nowCairo.hour + 1).clamp(8, 20)
                : day.hour;
            DateTime chosen =
                _cairoWallToInstant(day.year, day.month, day.day, hour);
            if (!chosen.isAfter(CairoDate.now)) {
              final DateTime tomorrow = nowCairo.add(const Duration(days: 1));
              chosen = _cairoWallToInstant(tomorrow.year, tomorrow.month,
                  tomorrow.day, AppLimits.defaultHour);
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
          // The next week, one tap each, scrolling sideways: today and tomorrow
          // are named, the rest carry their weekday, and the calendar stays for
          // anything further out. A customer booking for Friday should not have
          // to open a picker to find Friday.
          SizedBox(
            height: AppSpacing.xxl,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (int dayOffset = 0; dayOffset < 7; dayOffset++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(_dayLabel(l10n, nowCairo, dayOffset)),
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
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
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
                      .isAfter(CairoDate.now),
                  pastHint: l10n.slotPastHint,
                  onTap: () => controller.setScheduledAt(_cairoWallToInstant(
                      selectedCairo.year, selectedCairo.month, selectedCairo.day, hour)),
                ),
            ],
          ),
          if (draft.scheduledAt != null && !draft.scheduledAt!.isAfter(CairoDate.now))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.error_outline_rounded,
                      size: AppSpacing.iconSm, color: AppColors.danger),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      l10n.slotExpired,
                      style: theme.textTheme.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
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
                    final DateTime now = CairoDate.now;
                    // The stored value is an instant; the pickers want Cairo
                    // wall-clock fields. Handing them the instant showed the
                    // picker an hour or two behind what the card says.
                    final DateTime currentCairo =
                        CairoDate.toCairo(draft.scheduledAt!);
                    final DateTime? date = await showDatePicker(
                      context: context,
                      initialDate: draft.scheduledAt!.isBefore(now)
                          ? nowCairo
                          : currentCairo,
                      firstDate:
                          DateTime(nowCairo.year, nowCairo.month, nowCairo.day),
                      lastDate: nowCairo.add(AppLimits.schedulingWindow),
                      helpText: l10n.pickDate,
                      cancelText: l10n.cancel,
                      confirmText: l10n.confirm,
                    );
                    if (date == null || !context.mounted) {
                      return;
                    }
                    final TimeOfDay? time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(currentCairo),
                      helpText: l10n.pickTime,
                      cancelText: l10n.cancel,
                      confirmText: l10n.confirm,
                    );
                    if (time == null || !context.mounted) {
                      return;
                    }
                    final DateTime chosen = _cairoWallToInstant(
                        date.year, date.month, date.day, time.hour, time.minute);
                    if (!chosen.isAfter(CairoDate.now)) {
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
        // What is already decided, stated once, so the customer checks it here
        // rather than at the price. Nothing that has not been chosen appears:
        // no vehicle, no amount, no promise of arrival.
        if (draft.pickupZone != null || draft.items.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          SectionCard(
            title: l10n.summaryTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (draft.pickupZone != null && draft.dropoffZone != null)
                  Row(
                    children: <Widget>[
                      const Icon(Icons.route_rounded,
                          size: AppSpacing.iconSm, color: AppColors.inkMuted),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          '${draft.pickupZone!.displayName(l10n.isArabic)} - ${draft.dropoffZone!.displayName(l10n.isArabic)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                if (draft.items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.inventory_2_outlined,
                            size: AppSpacing.iconSm, color: AppColors.inkMuted),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            l10n.countedPieces(draft.items
                                .fold<int>(0, (int sum, QuoteItemDraft i) => sum + i.quantity)),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (draft.needsLoadingHelp)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.handshake_outlined,
                            size: AppSpacing.iconSm, color: AppColors.inkMuted),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(l10n.needsLoadingHelp,
                              style: theme.textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// «النهاردة», «بكرة», then the weekday of each day after that.
  String _dayLabel(AppLocalizations l10n, DateTime today, int offset) {
    switch (offset) {
      case 0:
        return l10n.dayToday;
      case 1:
        return l10n.dayTomorrow;
      case 2:
        return l10n.dayAfterTomorrow;
      default:
        return CairoDate.weekdayName(today.add(Duration(days: offset)), arabic: l10n.isArabic);
    }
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

/// The shared Cairo conversion, kept as a short name here because the grid
/// calls it once per hour.
DateTime _cairoWallToInstant(int year, int month, int day, int hour,
        [int minute = 0]) =>
    CairoDate.wallToInstant(year, month, day, hour, minute);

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
