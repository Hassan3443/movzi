import 'package:movzi_app/core/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show GestureBinding, PointerScrollEvent, PointerSignalEvent;

import '../../core/theme/tokens.dart';
import 'wide_page.dart';

/// The desktop layout patterns. Every wide screen is one of these five with its
/// own content, so the whole app solves the same three problems (grid, action
/// placement, long and empty content) the same way instead of per screen.
///
/// 1. [DashboardPage] - a main block and a side block on one grid (home).
/// 2. [TwoPanePage]   - a list pane and a detail pane (moves, tracking, feed).
/// 3. [FormPage]      - one column of inputs with the action in a fixed bar.
/// 4. [TablePage]     - a header row and aligned rows (wallet, history).
/// 5. [SettingsPage]  - grouped rows in a reading column (account).
///
/// Phone widths never see these: each screen keeps its own phone layout and
/// only switches to a pattern at [AppBreakpoints.wide].

/// One row of a [TablePage]: the cells, in reading order.
typedef TableRow = List<Widget>;

/// 1. Dashboard: a main block and a side block sharing one grid. The main
/// block takes the space it needs, the side block a fixed share, so the two
/// never drift apart as the window changes.
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    required this.main,
    required this.side,
    this.mainFlex = 6,
    this.sideFlex = 5,
    this.gap = AppSpacing.lg,
    super.key,
  });

  final Widget main;
  final Widget side;
  final int mainFlex;
  final int sideFlex;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(flex: mainFlex, child: main),
        SizedBox(width: gap),
        Expanded(flex: sideFlex, child: side),
      ],
    );
  }
}

/// 2. Two panes: the list on the leading edge, the detail beside it. The list
/// keeps a fixed comfortable width; the detail takes what is left. A list that
/// grows to fill 1440 is unreadable, and a detail squeezed into a column wastes
/// the window.
class TwoPanePage extends StatelessWidget {
  const TwoPanePage({
    required this.list,
    required this.detail,
    this.listWidth = AppWide.listPane,
    this.gap = AppSpacing.lg,
    super.key,
  });

  final Widget list;
  final Widget detail;
  final double listWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(width: listWidth, child: list),
        SizedBox(width: gap),
        Expanded(child: detail),
      ],
    );
  }
}

/// 3. Form: one column of inputs, capped to a reading width, with the action
/// pinned in a bar at the foot of the screen so it never floats mid page and
/// never scrolls away from the fields it commits.
class FormPage extends StatefulWidget {
  const FormPage({
    required this.body,
    required this.action,
    this.aside,
    this.asideWidth = 360,
    this.maxWidth = AppBreakpoints.column,
    super.key,
  });

  final Widget body;
  final Widget action;

  /// What the person needs in front of them while they fill the fields: the
  /// answers so far. It sits outside the scrolling column, so it stays put
  /// while the fields move, and it never repeats a field that is editable in
  /// the column - it states, it does not offer another way in.
  final Widget? aside;
  final double asideWidth;
  final double maxWidth;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  /// The form column's own scroll position. The column owns the scrolling, so
  /// the page can hand it wheel and trackpad input that landed somewhere else.
  final ScrollController _form = ScrollController();

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  // Let the scrollable under the pointer consume the signal first. Only use
  // the form as a fallback for empty space or a summary that cannot scroll.
  Widget _wheelGoesToForm(Widget child) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: (PointerSignalEvent event) {
        if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
        // AnimatedSwitcher can briefly attach both the old and the new step.
        if (_form.positions.length != 1) return;
        final ScrollPosition position = _form.position;
        if (!position.hasContentDimensions || !position.hasPixels ||
            !position.physics.shouldAcceptUserOffset(position)) {
          return;
        }
        final double delta = event.scrollDelta.dy;
        if ((delta > 0 && position.extentAfter == 0) ||
            (delta < 0 && position.extentBefore == 0)) {
          return;
        }
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          if (mounted && _form.positions.length == 1 && _form.position == position) {
            position.pointerScroll(delta);
          }
        });
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final Widget? aside = widget.aside;
    final double maxWidth = widget.maxWidth;
    final double asideWidth = widget.asideWidth;
    final Widget action = widget.action;
    // The column's scroll view has to be the one this page can drive, whatever
    // platform it runs on: on web and desktop a ListView does not attach to a
    // PrimaryScrollController unless the page says so.
    final Widget body = PrimaryScrollController(
      controller: _form,
      automaticallyInheritForPlatforms: <TargetPlatform>{defaultTargetPlatform},
      child: widget.body,
    );
    final Widget column = WidePage(
      padding: EdgeInsets.zero,
      child: WideColumn(maxWidth: maxWidth, child: body),
    );
    return Column(
      children: <Widget>[
        Expanded(
          child: aside == null || !wide
              ? column
              : WidePage(
                  padding: EdgeInsets.zero,
                  child: LayoutBuilder(builder: (BuildContext context, BoxConstraints box) {
                    // The column and its aside are one page: the aside sits
                    // immediately beside the column at the app's own gutter, and
                    // the pair is centred on the grid as a unit rather than each
                    // pinned to an opposite edge.
                    const double gutter = AppSpacing.lg;
                    final double colWidth =
                        (box.maxWidth - asideWidth - gutter).clamp(0.0, maxWidth);
                    return _wheelGoesToForm(Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          SizedBox(
                            width: colWidth,
                            child: WideColumn(maxWidth: maxWidth, child: body),
                          ),
                          const SizedBox(width: gutter),
                          SizedBox(width: asideWidth, child: aside),
                        ],
                      ),
                    ));
                  }),
                ),
        ),
        Material(
          color: AppColors.surface,
          elevation: AppElevation.overlay,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              // The bar carries the same geometry as the body above it: the
              // action sits in the column, on the column's own edges, with the
              // aside's width left empty beside it.
              child: aside == null || !wide
                  ? WidePage(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: WideColumn(maxWidth: maxWidth, child: action),
                    )
                  : WidePage(
                      padding: EdgeInsets.zero,
                      child: LayoutBuilder(builder: (BuildContext context, BoxConstraints box) {
                        const double gutter = AppSpacing.lg;
                        final double colWidth =
                            (box.maxWidth - asideWidth - gutter).clamp(0.0, maxWidth);
                        return Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              SizedBox(width: colWidth, child: action),
                              const SizedBox(width: gutter),
                              SizedBox(width: asideWidth, child: const SizedBox.shrink()),
                            ],
                          ),
                        );
                      }),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 4. Table: a header row and the rows under it, sharing one set of column
/// widths so the numbers line up down the page instead of drifting per row.
class TablePage extends StatelessWidget {
  const TablePage({
    required this.header,
    required this.rows,
    this.flex = const <int>[4, 3, 2, 2],
    super.key,
  });

  final TableRow header;
  final List<TableRow> rows;
  final List<int> flex;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    Widget line(TableRow cells, {required bool head}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            for (final (i, cell) in cells.indexed)
              Expanded(
                flex: i < flex.length ? flex[i] : 2,
                child: DefaultTextStyle.merge(
                  style: head
                      ? theme.textTheme.labelMedium?.copyWith(color: AppColors.inkMuted)
                      : theme.textTheme.bodyMedium,
                  child: Align(alignment: AlignmentDirectional.centerStart, child: cell),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        line(header, head: true),
        const Divider(height: 1),
        for (final TableRow row in rows) ...<Widget>[
          line(row, head: false),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

/// 5. Settings: groups of rows in a reading column. Each group is a card with
/// a heading; the rows inside share one height and one alignment, so a settings
/// page reads as a list of decisions rather than a pile of tiles.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.groups, this.maxWidth = AppBreakpoints.column, super.key});

  final List<Widget> groups;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return WideColumn(
      maxWidth: maxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (i, group) in groups.indexed) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            group,
          ],
        ],
      ),
    );
  }
}
