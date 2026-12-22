import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The status filter, as one segmented row instead of four outlined chips.
///
/// The chips were as tall as a button and as heavy as the cards they filtered;
/// a customer scanning the page read them as actions. This is one surface, the
/// selection is a tinted pill inside it, and the whole row is 44 high with a
/// 48 touch target.
class MoveStatusTabs extends StatelessWidget {
  const MoveStatusTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
    super.key,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool still = MediaQuery.disableAnimationsOf(context);
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.greenTint,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(AppSpacing.xxs),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: labels[i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: still ? Duration.zero : AppMotion.change,
                    curve: AppMotion.curve,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                        color: i == index ? AppColors.deepGreen : AppColors.inkMuted,
                        fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
