import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// A sheet on a phone, a dialog on a desktop.
///
/// A bottom sheet pinned to the bottom edge of a 1440-wide window is a phone
/// control on a screen that has no bottom edge: it covers the last row of the
/// table behind it and puts its actions a mouse-travel away from the thing they
/// act on. On a wide window the same content opens centred, at a reading width,
/// and scrolls inside itself.
Future<T?> showSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool showDragHandle = false,
  Color? backgroundColor,
  ShapeBorder? shape,
}) {
  final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
  // A dialog is a place a keyboard user has to walk through and walk back out of.
  // Grouping the traversal keeps Tab inside the dialog instead of wandering into
  // the page behind it, and Flutter returns focus to the control that opened the
  // route when it closes (audit page 12).
  WidgetBuilder grouped(WidgetBuilder inner) => (BuildContext ctx) => FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Builder(builder: inner),
      );
  if (!wide) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      showDragHandle: showDragHandle,
      backgroundColor: backgroundColor,
      shape: shape,
      builder: grouped(builder),
    );
  }
  return showDialog<T>(
    context: context,
    builder: (BuildContext dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Builder(builder: grouped(builder)),
        ),
      ),
    ),
  );
}
