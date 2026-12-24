import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// One row in a settings group: icon, label, optional current value, and the
/// chevron that points the way the language reads.
///
/// The account screen used a card per setting, which made four short rows into
/// four bordered boxes and pushed the last one off the screen.
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon,
    required this.label,
    this.value,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
    this.switchValue,
    this.onSwitchChanged,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? value;

  /// A line under the label, for a fact the row states rather than a value it
  /// shows on the trailing edge.
  final String? subtitle;
  final VoidCallback? onTap;

  /// Overrides the chevron - a switch, a spinner, a badge.
  final Widget? trailing;
  final bool destructive;

  /// When set, the row ends in a switch instead of a chevron.
  final bool? switchValue;
  final ValueChanged<bool>? onSwitchChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color ink = destructive ? AppColors.danger : AppColors.ink;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            Icon(icon,
                size: AppSpacing.iconAction,
                color: destructive ? AppColors.danger : AppColors.deepGreen),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: 2,
                    children: [
                      Text(label, style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 15, fontWeight: FontWeight.w500, color: ink,
                      )),
                      if (value != null)
                        Text(value!, style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 14, color: AppColors.inkMuted)),
                    ],
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.inkMuted)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (switchValue != null)
              Switch.adaptive(
                value: switchValue!,
                onChanged: onSwitchChanged,
                activeTrackColor: AppColors.deepGreen,
              )
            else if (trailing != null)
              trailing!
            else if (onTap != null)
              const Icon(Icons.chevron_right_rounded,
                  size: AppSpacing.iconMd, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// A titled group of [SettingsTile]s on one surface, with a hairline between
/// rows and nothing around the group but air.
class SettingsSection extends StatelessWidget {
  const SettingsSection({required this.title, required this.children, super.key});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxs, 0, AppSpacing.xxs, AppSpacing.xs),
            child: Text(title!,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: AppColors.inkMuted, fontWeight: FontWeight.w600)),
          ),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              children: <Widget>[
                for (int i = 0; i < children.length; i++) ...<Widget>[
                  children[i],
                  if (i < children.length - 1)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: AppSpacing.xxl + AppSpacing.xs),
                      child: Container(height: 1, color: AppColors.divider),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
