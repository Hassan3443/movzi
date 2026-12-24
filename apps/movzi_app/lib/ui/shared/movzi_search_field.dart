import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The compact search control: 48 high, one border, a clear button that only
/// exists when there is something to clear.
///
/// The history screen used a default Material field, which is 56 high before
/// its own padding and read as the page's main control rather than a way to
/// find a move.
class MovziSearchField extends StatelessWidget {
  const MovziSearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onClear,
    this.clearTooltip,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        style: theme.textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
          filled: true,
          fillColor: AppColors.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          prefixIcon: const Icon(Icons.search_rounded,
              size: AppSpacing.iconMd, color: AppColors.inkMuted),
          prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: clearTooltip,
                  icon: const Icon(Icons.close_rounded, size: AppSpacing.iconMd),
                  onPressed: onClear,
                ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.outline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.outline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.deepGreen, width: 1.4),
          ),
        ),
      ),
    );
  }
}
