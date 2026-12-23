import 'package:movzi_app/core/material.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/theme/tokens.dart';
import '../shared/movzi_search_field.dart';
import '../shared/move_status_tabs.dart';
import '../../l10n/app_localizations.dart';

/// The vehicle class the way a reviewer says it. A queue that prints `V2` makes
/// every operator hold a code table in their head.
/// The vehicle class in the reader's language. [arabic] is required: it used to
/// default to Arabic, and every English ops screen quietly printed the Arabic
/// class name because nobody passed it.
String opsVehicleName(String? code, {required bool arabic}) {
  final VehicleClassInfo? info = VehicleCatalog.byCode(code);
  if (info == null) return code ?? '—';
  return info.name(arabic: arabic);
}

/// Search, filter and sort, in one row above every queue.
///
/// The three queues ask the same three questions, so they get the same control:
/// a search field that fits the queue's own keys, a row of status filters, and
/// a sort that says which end of the queue it is showing.
class OpsToolbar extends StatelessWidget {
  const OpsToolbar({
    required this.controller,
    required this.hint,
    required this.onSearch,
    required this.filters,
    required this.filterIndex,
    required this.onFilter,
    this.sortLabel,
    this.sortItems = const <String>[],
    this.onSort,
    this.clearTooltip,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSearch;
  final List<String> filters;
  final int filterIndex;
  final ValueChanged<int> onFilter;
  final String? sortLabel;
  final List<String> sortItems;
  final ValueChanged<int>? onSort;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: MovziSearchField(
                  controller: controller,
                  hint: hint,
                  onChanged: onSearch,
                  clearTooltip: clearTooltip,
                  onClear: () {
                    controller.clear();
                    onSearch('');
                  },
                ),
              ),
              if (sortItems.isNotEmpty && onSort != null) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                PopupMenuButton<int>(
                  tooltip: sortLabel,
                  onSelected: onSort,
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
                    for (int i = 0; i < sortItems.length; i++)
                      PopupMenuItem<int>(value: i, child: Text(sortItems[i])),
                  ],
                  child: Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: const Icon(Icons.swap_vert_rounded, color: AppColors.deepGreen),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          MoveStatusTabs(labels: filters, index: filterIndex, onChanged: onFilter),
        ],
      ),
    );
  }
}

/// One row of a queue, as a surface. Mobile queues are cards; the desktop
/// table is the same information with the columns lined up.
class OpsQueueCard extends StatelessWidget {
  const OpsQueueCard({required this.child, this.onTap, this.selected = false, super.key});

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusCard);
    return Material(
      color: selected ? AppColors.greenTint : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.deepGreen : AppColors.divider,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: child,
        ),
      ),
    );
  }
}

/// A column of a table: its header, and how much of the width it takes.
class OpsColumn {
  const OpsColumn(this.label, this.flex, {this.align = TextAlign.start});

  final String label;
  final int flex;
  final TextAlign align;
}

/// The desktop queue. A card stretched across 1440 puts a name at one edge and
/// its status at the other, so the operators who work on a big screen get rows
/// that line up instead.
class OpsTable extends StatelessWidget {
  const OpsTable({
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.selectedIndex,
    super.key,
  });

  final List<OpsColumn> columns;

  /// Each row is one cell per column, in the same order.
  final List<List<Widget>> rows;
  final ValueChanged<int>? onRowTap;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    Widget line(List<Widget> cells, {required bool header, int? index}) {
      final bool selected = index != null && index == selectedIndex;
      return Material(
        color: selected
            ? AppColors.greenTint
            : (index != null && index.isOdd ? AppColors.offWhite : AppColors.surface),
        child: InkWell(
          onTap: index == null || onRowTap == null ? null : () => onRowTap!(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < columns.length; i++)
                  Expanded(
                    flex: columns[i].flex,
                    // Columns need air between them: a count and the date beside
                    // it were reading as one number.
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Align(
                      alignment: columns[i].align == TextAlign.end
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: DefaultTextStyle.merge(
                        style: header
                            ? theme.textTheme.labelSmall
                                ?.copyWith(color: AppColors.inkMuted, fontWeight: FontWeight.w700)
                            : theme.textTheme.bodySmall ?? const TextStyle(),
                        child: cells[i],
                      ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          line(<Widget>[for (final OpsColumn column in columns) Text(column.label)],
              header: true),
          const Divider(height: 1),
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            line(rows[i], header: false, index: i),
            if (i < rows.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

/// The header above a queue: what it is, and how much of it is waiting.
class OpsQueueHeader extends StatelessWidget {
  const OpsQueueHeader({required this.title, this.count, this.action, this.showTitle = true, super.key});

  final bool showTitle;

  final String title;
  final String? count;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xxs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (showTitle)
                  Text(title,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (count != null)
                  Text(count!,
                      style:
                          theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// The foot of a paged desk: how much of the queue is on screen, and one way to
/// ask for the rest. It sits outside the scrolling list so the number does not
/// scroll away from the rows it counts.
class OpsPagedFooter extends StatelessWidget {
  const OpsPagedFooter({
    required this.shown,
    required this.total,
    required this.hasMore,
    required this.busy,
    required this.onMore,
    this.pageSize,
    this.onPageSize,
    super.key,
  });

  final int shown;
  final int total;
  final bool hasMore;
  final bool busy;
  final Future<void> Function() onMore;

  /// Present on a desk-sized window: 20, 50 or 100 rows at a time. Absent on a
  /// phone, where a page is what fits and the only useful control is "more".
  final int? pageSize;
  final ValueChanged<int>? onPageSize;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    if (shown == 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Text(
            l.opsShownOf('$shown', '$total'),
            style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          const Spacer(),
          if (pageSize != null && onPageSize != null) ...<Widget>[
            PopupMenuButton<int>(
              tooltip: l.opsPageSize,
              initialValue: pageSize,
              onSelected: onPageSize,
              itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
                for (final int size in const <int>[20, 50, 100])
                  PopupMenuItem<int>(value: size, child: Text('$size')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('$pageSize', style: text.bodySmall),
                    const Icon(Icons.expand_more_rounded, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          if (hasMore)
            TextButton.icon(
              onPressed: busy ? null : () => onMore(),
              icon: busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded, size: 18),
              label: Text(l.opsLoadMore),
            ),
        ],
      ),
    );
  }
}
