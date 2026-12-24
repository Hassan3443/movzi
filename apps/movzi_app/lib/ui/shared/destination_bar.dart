import 'package:movzi_app/core/material.dart';
import '../../core/theme/tokens.dart';
import 'brand_action.dart';
import 'brand_mark.dart';

typedef Destination = ({IconData icon, String label, Widget screen});

/// The action a shell's bar carries in the middle, when the product's main
/// action is not a destination. Personal booking is one: it opens the booking
/// flow and leaves the person on the tab they were reading.
typedef CenterAction = ({String label, IconData icon, VoidCallback onPressed});

class DestinationShell extends StatefulWidget {
  const DestinationShell(
      {required this.index,
      required this.select,
      required this.pages,
      this.highlightIndex,
      this.centerAction,
      super.key});
  final int index;
  final ValueChanged<int> select;
  final List<Destination> pages;

  /// One destination drawn as the product's main action rather than as a tab:
  /// the business app's booking button sits in the middle of five and has to
  /// read as the thing to press. Null everywhere else, so the driver and
  /// operations shells are unchanged.
  final int? highlightIndex;

  /// An action with no destination of its own: drawn as the same raised branded
  /// disc in the middle of the bar, never selected, never remembered.
  final CenterAction? centerAction;

  @override
  State<DestinationShell> createState() => _DestinationShellState();
}

class _DestinationShellState extends State<DestinationShell> {
  final visited = <int>{};
  int get index => widget.index;

  /// True when the bar carries a raised disc, so the surface starts lower and
  /// the disc has room to sit above it.
  bool get _raised => widget.centerAction != null || widget.highlightIndex != null;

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
        bottomNavigationBar: wide ? null : _bar(context));
  }

  /// Where the branded action sits in the bar: the middle of the destinations.
  /// Four destinations put it third, which is the middle of five slots.
  int get _actionSlot =>
      widget.centerAction == null ? -1 : (widget.pages.length / 2).round();

  Widget _bar(BuildContext context) {
    final pages = widget.pages;
    final CenterAction? action = widget.centerAction;
    final int slot = _actionSlot;
    final double lift = _raised ? BrandAction.raise : 0;
    final List<Widget> slots = <Widget>[];
    for (int i = 0; i < pages.length; i++) {
      if (i == slot) {
        slots.add(Expanded(child: _centred(BrandAction(
            label: action!.label, icon: action.icon, onPressed: action.onPressed))));
      }
      if (i == widget.highlightIndex) {
        // A destination that is the product's main action: same disc, same
        // place, but pressing it changes page, so it can read as selected.
        slots.add(Expanded(child: _centred(BrandAction(
            label: pages[i].label,
            icon: pages[i].icon,
            selected: i == index,
            onPressed: () => widget.select(i)))));
      } else {
        slots.add(Expanded(child: _tab(context, i, pages[i])));
      }
    }
    return Stack(clipBehavior: Clip.none, children: <Widget>[
      // The navigation surface, starting below the disc so the disc reads as
      // raised out of it rather than pasted onto it.
      Positioned(
        left: 0,
        right: 0,
        top: lift,
        bottom: 0,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          // With a disc the row starts at the bar's top edge: the surface
          // begins `lift` lower, so the disc is the part that rises out of it.
          padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xs, lift > 0 || !_raised ? 0 : AppSpacing.xs,
              AppSpacing.xs, _raised ? AppSpacing.xs : 0),
          child: Row(crossAxisAlignment: _raised ? CrossAxisAlignment.end : CrossAxisAlignment.center, children: slots),
        ),
      ),
    ]);
  }

  /// Centres a slot's disc across its column without taking the bar's whole
  /// height: a bare Center under loose constraints fills what it is given, and
  /// the bar then measured the height of the screen.
  Widget _centred(Widget child) =>
      Align(alignment: AlignmentDirectional.center, heightFactor: 1, child: child);

  /// The side rail a wide window navigates with. Same destinations as the
  /// bottom bar, stacked, with the branded action as a filled button: a disc
  /// floating in a rail is a phone pattern stretched, so the same action is
  /// drawn the way a wide layout draws a button.
  Widget _rail(BuildContext context, {required bool labelled}) {
    final pages = widget.pages;
    final CenterAction? action = widget.centerAction;
    final int slot = _actionSlot;
    final bool roomy = labelled;
    return Material(
        color: AppColors.surface,
        elevation: AppElevation.overlay,
        child: SafeArea(
            left: false,
            child: Container(
                width: labelled ? 132 : 76,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs, vertical: AppSpacing.sm),
                child: Column(children: <Widget>[
                  const Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.md),
                      child: MovziMark(size: 40, color: AppColors.deepGreen)),
                  for (final (i, page) in pages.indexed) ...<Widget>[
                    if (i == slot)
                      Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: BrandActionButton(
                            label: action!.label,
                            icon: action.icon,
                            expand: false,
                            onPressed: action.onPressed,
                          )),
                    if (i == widget.highlightIndex)
                      Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: BrandActionButton(
                            label: page.label,
                            expand: false,
                            onPressed: () => widget.select(i),
                          ))
                    else
                      Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: _tab(context, i, page, tall: true, labelled: roomy)),
                  ],
                ]))));
  }

  Widget _tab(BuildContext context, int i, Destination page,
      {bool tall = false, bool labelled = true}) {
    final bool active = i == index;
    final ThemeData theme = Theme.of(context);
    final Color ink = active ? AppColors.deepGreen : AppColors.inkMuted;
    final Duration change =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change;
    return Semantics(
        label: page.label,
        selected: active,
        button: true,
        child: InkWell(
            onTap: () => widget.select(i),
            child: Container(
                constraints: const BoxConstraints(minHeight: AppSpacing.touchMin),
                padding: EdgeInsets.symmetric(
                    vertical: AppSpacing.xs, horizontal: tall ? AppSpacing.xxs : 0),
                child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  AnimatedContainer(
                    duration: change,
                    curve: AppMotion.curve,
                    width: 44,
                    height: 26,
                    decoration: BoxDecoration(
                      color: active ? AppColors.greenTint : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: Icon(page.icon, size: 22, color: ink),
                  ),
                  if (labelled) ...<Widget>[
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(page.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        softWrap: false,
                        style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 12,
                            color: ink,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                    ),
                  ],
                ]))));
  }
}
