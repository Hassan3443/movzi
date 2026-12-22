import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import 'responsive_sheet.dart';

/// The language choice, as one sheet: two options, the current one marked, and
/// the change applied the moment it is picked.
Future<String?> showLanguageSheet(
  BuildContext context, {
  required bool arabic,
  required String title,
}) {
  return showSheet<String>(
    context,
    builder: (BuildContext context) {
      final ThemeData theme = Theme.of(context);
      Widget option(String label, String code, bool selected) {
        return InkWell(
          onTap: () => Navigator.of(context).pop(code),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(children: <Widget>[
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: selected ? AppColors.deepGreen : AppColors.inkMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
              ),
              if (selected) const Icon(Icons.check_rounded, color: AppColors.deepGreen),
            ]),
          ),
        );
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xs),
              child: Text(title,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            option('العربية', 'ar', arabic),
            option('English', 'en', !arabic),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      );
    },
  );
}
