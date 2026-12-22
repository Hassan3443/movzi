import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// One confirmation, in the shape every confirmation in the app has.
///
/// The button roles are the point. The action that changes something is always
/// the filled button, on the side the finger ends on; the way out is always a
/// text button beside it. Before this, the same question was asked two ways on
/// two screens - a filled cancel and a text confirm on one, the reverse on
/// another - so a driver who had learned one dialog pressed the wrong button on
/// the next.
///
/// The tone carries the meaning: [DialogTone.danger] is for the action that
/// cannot be undone (cancel the move, close the account) and paints the confirm
/// button red. [DialogTone.standard] is every other confirmation.
enum DialogTone { standard, danger }

Future<bool> showMovziConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  DialogTone tone = DialogTone.standard,
  bool dismissible = true,
}) async {
  final ThemeData theme = Theme.of(context);
  final bool danger = tone == DialogTone.danger;
  final bool? answer = await showDialog<bool>(
    context: context,
    barrierDismissible: dismissible,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: Text(message, style: theme.textTheme.bodyMedium),
      actionsPadding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: AppColors.onDark,
                )
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return answer ?? false;
}
