import 'package:movzi_app/core/material.dart';
import '../../core/theme/tokens.dart';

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
    return Scaffold(
        body: IndexedStack(index: index, children: [
          for (final (i, page) in pages.indexed)
            HeroMode(
                enabled: index == i,
                child: TickerMode(
                    enabled: index == i,
                    child: visited.contains(i) ? page.screen : const SizedBox.shrink())),
        ]),
        bottomNavigationBar: Material(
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

  Widget _tab(BuildContext context, int i, Destination page) {
    final active = i == index;
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Semantics(
        selected: active,
        button: true,
        child: Material(
            borderRadius: radius,
            animationDuration:
                MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change,
            color: active ? AppColors.deepGreen : AppColors.surface,
            child: InkWell(
                onTap: () => widget.select(i),
                borderRadius: radius,
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      // The active tab is a deep-green pill: its icon has to be the
                      // light ink, or it disappears into the pill it just lit up.
                      Icon(page.icon, color: active ? AppColors.onDark : AppColors.inkMuted),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(page.label,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: active ? AppColors.onDark : AppColors.inkMuted)),
                    ])))));
  }
}
