import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The desktop grid. Every wide screen lays its content out inside this one
/// width and centres it, so the hero of one screen and the list under it (and
/// the next screen's content) all start on the same edge.
class WidePage extends StatelessWidget {
  const WidePage({
    required this.child,
    this.padding,
    this.maxWidth = AppWide.shell,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// The page's own ceiling, from [AppWide]: a list of rows and a hero do not
  /// want the same width.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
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

/// The pinned action bar for a wide screen. It inherits the page's content
/// width - the same shell inset the body uses - and puts the action on the
/// grid's leading edge, so the bar is part of the page rather than a strip laid
/// over it. The alignment is the caller's: a form pins to the leading edge, a
/// two-pane screen pins to the pane the action belongs to.
class WideActionBar extends StatelessWidget {
  const WideActionBar({
    required this.child,
    this.columnWidth = AppBreakpoints.column,
    this.alignment = AlignmentDirectional.centerStart,
    super.key,
  });

  final Widget child;
  final double columnWidth;
  final AlignmentDirectional alignment;

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final double inset = width > AppWide.shell ? (width - AppWide.shell) / 2 : AppSpacing.driverScreen;
    return Material(
      color: AppColors.surface,
      elevation: AppElevation.overlay,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: inset, vertical: AppSpacing.sm),
          // A bar must not hold an expanding widget: Align without a height
          // factor would take the whole window and push the body off screen.
          child: Align(
            alignment: alignment,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: columnWidth),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
