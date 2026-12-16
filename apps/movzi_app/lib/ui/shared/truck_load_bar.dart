import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// The load, drawn inside the truck.
///
/// The cargo box is the bar: it fills from the rear door, which sits on the right in
/// Arabic so the fill runs the same way the page reads. The percentage sits above the
/// drawing and the volume sits inside it; the weight gets a thin bar underneath, because
/// the class is picked by volume and the weight only has to stay under the payload.
class TruckLoadBar extends StatelessWidget {
  const TruckLoadBar({
    required this.volumePct,
    required this.weightPct,
    required this.volumeM3,
    required this.weightKg,
    required this.payloadKg,
    required this.over,
    required this.arabic,
    this.caption,
    super.key,
  });

  final double volumePct;
  final double weightPct;
  final double volumeM3;
  final double weightKg;
  final double payloadKg;
  final bool over;
  final bool arabic;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double clamped = volumePct.clamp(0, 100).toDouble();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  caption ?? '',
                  style: theme.textTheme.labelMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ),
              Text(
                '${volumePct.round()}%',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          AspectRatio(
            aspectRatio: 320 / 152,
            child: CustomPaint(
              painter: _TruckPainter(
                fillFraction: clamped / 100,
                over: over,
                label: _volumeLabel(),
                textDirection: Directionality.of(context),
                labelStyle: theme.textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (weightPct.clamp(0, 100).toDouble()) / 100,
              minHeight: 6,
              backgroundColor: AppColors.divider,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deepGreen),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            arabic
                ? 'الوزن ${weightKg.round()} / ${payloadKg.round()} كجم'
                : 'Weight ${weightKg.round()} / ${payloadKg.round()} kg',
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            textAlign: TextAlign.start,
          ),
        ],
      ),
    );
  }

  /// The volume inside the cargo box, in the same unit string the header uses:
  /// the Arabic screen says م³ in both places, the English one m³.
  String _volumeLabel() {
    final String value = volumeM3.toStringAsFixed(volumeM3 == volumeM3.roundToDouble() ? 0 : 1);
    return arabic ? '$value م³' : '$value m³';
  }
}

class _TruckPainter extends CustomPainter {
  _TruckPainter({
    required this.fillFraction,
    required this.over,
    required this.label,
    required this.textDirection,
    required this.labelStyle,
  });

  final double fillFraction;
  final bool over;
  final String label;
  final TextDirection textDirection;
  final TextStyle labelStyle;

  static const Rect _box = Rect.fromLTWH(108, 18, 202, 104);

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 320;
    final double sy = size.height / 152;
    canvas.save();
    canvas.scale(sx, sy);

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.divider;
    final Paint fill = Paint()..color = over ? AppColors.danger.withAlpha(120) : AppColors.lime;

    // The box, then the load inside it, filling from the rear door on the right. The load
    // is clipped to the inside of the outline: a full box used to paint right up to the
    // edge and past the rounded corner, so the fill showed outside the cargo box.
    final RRect box = RRect.fromRectAndRadius(_box, const Radius.circular(5));
    canvas.drawRRect(box, Paint()..color = AppColors.surface);
    final RRect inside = RRect.fromRectAndRadius(_box.deflate(2), const Radius.circular(3));
    final double fillWidth = (inside.width * fillFraction).clamp(3, inside.width).toDouble();
    canvas.save();
    canvas.clipRRect(inside);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(inside.right - fillWidth, inside.top, fillWidth, inside.height),
        const Radius.circular(3),
      ),
      fill,
    );
    canvas.restore();
    canvas.drawRRect(box, stroke);

    // Cab and window.
    final Path cab = Path()
      ..moveTo(26, 56)
      ..lineTo(76, 56)
      ..lineTo(98, 82)
      ..lineTo(98, 122)
      ..lineTo(26, 122)
      ..close();
    canvas.drawPath(cab, Paint()..color = AppColors.offWhite);
    canvas.drawPath(cab, stroke);
    canvas.drawRect(const Rect.fromLTWH(38, 64, 28, 18), Paint()..color = AppColors.divider);

    // Wheels and ground.
    final Paint wheel = Paint()..color = AppColors.ink;
    for (final double cx in <double>[56, 150, 250]) {
      canvas.drawCircle(Offset(cx, 132), 13, wheel);
    }
    canvas.drawLine(
      const Offset(14, 146),
      const Offset(312, 146),
      Paint()
        ..color = AppColors.divider
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    // The volume, centred in the box.
    final TextPainter painter = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    painter.paint(
      canvas,
      Offset(_box.center.dx - painter.width / 2, _box.center.dy - painter.height / 2),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TruckPainter old) =>
      old.fillFraction != fillFraction || old.over != over || old.label != label;
}
