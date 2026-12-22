import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The title block every customer page starts with.
///
/// One size, one weight, one set of margins across My Moves, My Payments and My
/// Account: the three screens used to each pick their own, so switching tabs
/// moved the heading under the thumb.
class MovziPageHeader extends StatelessWidget {
  const MovziPageHeader({
    required this.title,
    this.action,
    this.iconAction,
    this.subtitle,
    super.key,
  });

  final String title;

  /// Optional line under the title. Kept for a count or a period, never for a
  /// sentence explaining the screen.
  final String? subtitle;

  /// A compact action on the trailing edge - "نقلة جديدة" - that must not
  /// compete with the page's own primary action.
  final Widget? action;

  /// The same action with no words, for a narrow screen or a large text scale,
  /// where the labelled button would push the title off the row.
  final Widget? iconAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool tight = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 22;
    final Widget? trailing = action == null
        ? null
        : (tight ? (iconAction ?? action) : action);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: AppColors.ink,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            // A ceiling on the action and a scale-down inside it: at a 1.6 text
            // scale the labelled button and the title cannot both keep their
            // natural width, and the row must not overflow to say so.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd,
                  child: trailing),
            ),
          ],
        ],
      ),
    );
  }
}
