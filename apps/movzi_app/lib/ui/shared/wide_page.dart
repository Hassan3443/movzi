import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The desktop grid. Every wide screen lays its content out inside this one
/// width and centres it, so the hero of one screen and the list under it (and
/// the next screen's content) all start on the same edge.
class WidePage extends StatelessWidget {
  const WidePage({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppWide.shell),
        child: Padding(
          padding: padding ?? const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

/// A block of reading inside [WidePage] that should not run the full width:
/// it stays on the grid's leading edge instead of drifting to the middle.
class WideColumn extends StatelessWidget {
  const WideColumn({required this.child, this.maxWidth = AppBreakpoints.column, super.key});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
