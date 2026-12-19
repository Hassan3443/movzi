import 'package:movzi_app/core/material.dart';
import '../../core/theme/tokens.dart';
import 'brand_mark.dart';

typedef Destination = ({IconData icon, String label, Widget screen});

class DestinationShell extends StatefulWidget {
  const DestinationShell(
      {required this.index, required this.select, required this.pages, super.key});
  final int index;
  final ValueChanged<int> select;
  final List<Destination> pages;
  @override
  State<DestinationShell> createState() => _DestinationShellState();
}

class _DestinationShellState extends State<DestinationShell> {
  final visited = <int>{};
  int get index => widget.index;
  @override
  Widget build(BuildContext context) {
    // Mount the current job before spending bandwidth on the wallet and feed.
    final pages = widget.pages;
    visited.add(index);
    // The review's ranges: a side rail from 600 (icons only until there is room
    // for words), and the bottom bar under that.
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= AppBreakpoints.compact;
    final bool labelled = width >= AppBreakpoints.roomy;
    return Scaffold(
        // A wide window gets a rail of its own: four tabs stretched across 1440
        // read as a phone bar with the gaps left in. It comes first in the row
        // so it lands on the leading edge, which in Arabic is the right.
        body: Row(children: <Widget>[
          if (wide) _rail(context, labelled: labelled),
          Expanded(
              child: IndexedStack(index: index, children: [
            for (final (i, page) in pages.indexed)
              HeroMode(
                  enabled: index == i,
                  child: TickerMode(
                      enabled: index == i,
                      child: visited.contains(i) ? page.screen : const SizedBox.shrink())),
          ])),
        ]),
        bottomNavigationBar: wide ? null : Material(
            color: AppColors.surface,
            elevation: AppElevation.overlay,
            child: SafeArea(
                top: false,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final (i, page) in pages.indexed) Expanded(child: _tab(context, i, page))
                    ])))));
  }

  /// The side rail a wide window navigates with. Same pills as the bottom bar,
  /// stacked: the destination sits at the leading edge, in the reading order.
  Widget _rail(BuildContext context, {required bool labelled}) {
    final pages = widget.pages;
    return Material(
        color: AppColors.surface,
        elevation: AppElevation.overlay,
        child: SafeArea(
            left: false,
            child: Container(
                width: labelled ? 112 : 76,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs, vertical: AppSpacing.sm),
                child: Column(children: <Widget>[
                  const Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.md),
                      child: MovziMark(size: 40, color: AppColors.deepGreen)),
                  for (final (i, page) in pages.indexed)
                    Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: _tab(context, i, page, tall: true, labelled: labelled)),
                ]))));
  }

  Widget _tab(BuildContext context, int i, Destination page,
      {bool tall = false, bool labelled = true}) {
    final active = i == index;
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Semantics(
        // The label is on the control, not only in the text beside the icon: a
        // rail that drops its words at narrow widths must still say what each
        // destination is to a screen reader.
        label: page.label,
        selected: active,
        button: true,
        child: Material(
            borderRadius: radius,
            animationDuration:
                MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change,
            // The active tab used to be a deep-green pill. On a phone in sunlight that is
            // a dark block under a dark bar; the lighter fill with a darker icon reads as
            // "this one" without swallowing the label (audit page 4).
            color: active ? AppColors.greenTint : AppColors.surface,
            child: InkWell(
                onTap: () => widget.select(i),
                borderRadius: radius,
                child: Padding(
                    padding: EdgeInsets.symmetric(
                        vertical: AppSpacing.xs, horizontal: tall ? AppSpacing.xxs : 0),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      // The active tab is a deep-green pill: its icon has to be the
                      // light ink, or it disappears into the pill it just lit up.
                      Icon(page.icon, color: active ? AppColors.deepGreen : AppColors.inkMuted),
                      if (labelled) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(page.label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                    color: active ? AppColors.deepGreen : AppColors.inkMuted,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                      ],
                    ])))));
  }
}
