import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// A route, drawn rather than spelled.
///
/// The separator used to be a word inside one string: « إلى » in Arabic and
/// "to" in English. Addresses are Arabic data, so the English build printed
/// Arabic on both sides of a Latin "to" - the sentence belonged to neither
/// language. The arrow is an icon, which every platform draws, and the two
/// places stay two runs of text with their own direction. The font has no
/// arrow glyph, so a typed "→" would have been a box.
class RouteInline extends StatelessWidget {
  const RouteInline({
    required this.pickup,
    required this.dropoff,
    required this.arabic,
    this.style,
    this.maxLines = 1,
    this.iconSize = 18,
    super.key,
  });

  final String pickup;
  final String dropoff;
  final bool arabic;
  final TextStyle? style;
  final int maxLines;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final TextStyle? text = style ?? Theme.of(context).textTheme.bodyMedium;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Text(pickup,
              style: text, maxLines: maxLines, overflow: TextOverflow.ellipsis),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Icon(
            // One icon, mirrored by the layout: arrow_forward points right in
            // English and left in Arabic, which is forward in both.
            Icons.arrow_forward_rounded,
            size: iconSize,
            color: AppColors.inkMuted,
          ),
        ),
        Flexible(
          child: Text(dropoff,
              style: text, maxLines: maxLines, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

/// The same route stacked: pickup above, drop-off below, with the two marks a
/// map uses. Cards use this because an address is two lines of Arabic and a
/// single inline row truncates both of them.
class RouteStack extends StatelessWidget {
  const RouteStack({
    required this.pickup,
    required this.dropoff,
    this.pickupDetail,
    this.dropoffDetail,
    this.style,
    this.connector = true,
    super.key,
  });

  final String pickup;
  final String dropoff;
  final String? pickupDetail;
  final String? dropoffDetail;
  final TextStyle? style;

  /// The line between the two marks, so the pair reads as one trip.
  final bool connector;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Row(
          icon: Icons.trip_origin_rounded,
          color: AppColors.greenMid,
          title: pickup,
          detail: pickupDetail,
          style: style,
        ),
        if (connector)
          // The column stretches its children, so the line needs an Align to keep
          // its own width: without it the 1.5-point rule filled the card.
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 7),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(width: 1.5, height: AppSpacing.sm, color: AppColors.divider),
            ),
          ),
        _Row(
          icon: Icons.place_rounded,
          color: AppColors.deepGreen,
          title: dropoff,
          detail: dropoffDetail,
          style: style,
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.color,
    required this.title,
    this.detail,
    this.style,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? detail;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title,
                  style: style ?? text.bodyLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              if (detail != null && detail!.trim().isNotEmpty)
                Text(detail!,
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}
