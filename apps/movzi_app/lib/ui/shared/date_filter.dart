import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import 'responsive_sheet.dart';

/// Which period the list covers. Shared by My Moves and My Payments so the same
/// question is answered the same way on both.
enum DatePeriod { all, today, week, month }

/// The compact control beside the search field: a calendar icon, the current
/// period only when it is not "all", and a dot when it is filtering.
class DateFilterButton extends StatelessWidget {
  const DateFilterButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.tooltip,
    super.key,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      button: true,
      label: tooltip ?? label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 48,
          padding: EdgeInsetsDirectional.symmetric(
              horizontal: active ? AppSpacing.sm : AppSpacing.none),
          constraints: const BoxConstraints(minWidth: 48),
          // The box is wider than the icon it holds, so the icon has to be put
          // in the middle of it: laid out from the start it hugged one edge of a
          // square that was meant to look like a button.
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.greenTint : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? AppColors.deepGreen : AppColors.divider),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
            const Icon(Icons.calendar_today_rounded,
                size: AppSpacing.iconSm, color: AppColors.deepGreen),
            if (active) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              Text(label,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontSize: 13, color: AppColors.deepGreen)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Opens the period picker: a bottom sheet on a phone, a dialog on a wide
/// window, the way the rest of the app handles a choice like this.
Future<DatePeriod?> showDateFilter(
  BuildContext context, {
  required DatePeriod current,
  required String title,
  required List<String> labels,
  required String resetLabel,
  required String applyLabel,
}) {
  int picked = current.index;
  return showSheet<DatePeriod>(
    context,
    builder: (BuildContext context) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setSheet) {
        final ThemeData theme = Theme.of(context);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
                child: Text(title,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ),
              for (int i = 0; i < labels.length; i++)
                InkWell(
                  onTap: () {
                    picked = i;
                    setSheet(() {});
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    child: Row(children: <Widget>[
                      Icon(
                        picked == i
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: picked == i ? AppColors.deepGreen : AppColors.inkMuted,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(labels[i],
                            style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight:
                                    picked == i ? FontWeight.w600 : FontWeight.w400)),
                      ),
                    ]),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.md),
                child: Row(children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(DatePeriod.all),
                      child: Text(resetLabel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.of(context).pop(DatePeriod.values[picked]),
                      child: Text(applyLabel),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    ),
  );
}
