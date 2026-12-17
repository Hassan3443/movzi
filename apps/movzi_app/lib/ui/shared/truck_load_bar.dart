import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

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
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              // The header states the volume, so the bar under it draws the
              // volume; the weight keeps its own line below.
              value: (volumePct.clamp(0, 100).toDouble()) / 100,
              minHeight: 6,
              backgroundColor: AppColors.divider,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.deepGreen),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            // "60 / 750" in an Arabic sentence is reordered by bidi into
            // "750 / 60", which reads as more than the payload. "of" has no slash
            // to reorder.
            arabic
                ? 'الوزن ${weightKg.round()} من ${payloadKg.round()} كجم'
                : 'Weight ${weightKg.round()} of ${payloadKg.round()} kg',
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            textAlign: TextAlign.start,
          ),
          AspectRatio(
            aspectRatio: 320 / 152,
            // The load is a widget laid out inside the cargo box's own rect, not a fill
            // painted by the truck's painter. Painted, it kept escaping the outline on the
            // price screen; as a Positioned child of a Stack bounded by the canvas it is
            // placed inside the box by construction and clipped by it.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double sx = constraints.maxWidth / _TruckPainter.canvasWidth;
                final double sy = constraints.maxHeight / _TruckPainter.canvasHeight;
                final Rect box = _TruckPainter.boxInPixels(sx, sy);
                final double inset = 2 * sx;
                final double innerWidth = box.width - inset * 2;
                final double fillWidth =
                    (innerWidth * clamped / 100).clamp(3.0, innerWidth).toDouble();
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: <Widget>[
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TruckPainter(over: over),
                      ),
                    ),
                    Positioned(
                      left: box.right - inset - fillWidth,
                      top: box.top + inset,
                      width: fillWidth,
                      height: box.height - inset * 2,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3 * sx),
                        child: ColoredBox(
                          color: over ? AppColors.danger.withAlpha(120) : AppColors.deepGreen,
                        ),
                      ),
                    ),
                    Positioned(
                      left: box.left,
                      top: box.top,
                      width: box.width,
                      height: box.height,
                      child: Center(
                        // The label sits across the cargo block, which is part
                        // dark and part light: a plate behind the number keeps
                        // the one figure the diagram exists to show legible on
                        // both.
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _volumeLabel(),
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.headlineSmall!.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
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
  _TruckPainter({required this.over});

  final bool over;

  /// The drawing's own coordinate space. The widget scales it to the space it is given.
  static const double canvasWidth = 320;
  static const double canvasHeight = 152;

  static const Rect _box = Rect.fromLTWH(108, 18, 202, 104);

  /// The cargo box in the widget's pixels, so the load and the volume label can be laid
  /// out as widgets in exactly the place the painter draws the outline.
  static Rect boxInPixels(double sx, double sy) =>
      Rect.fromLTWH(_box.left * sx, _box.top * sy, _box.width * sx, _box.height * sy);

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / canvasWidth;
    final double sy = size.height / canvasHeight;
    canvas.save();
    canvas.scale(sx, sy);

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.divider;

    // The cargo box, drawn empty: the load itself is a widget above this painter, and the
    // volume is a Text inside it.
    final RRect box = RRect.fromRectAndRadius(_box, const Radius.circular(5));
    canvas.drawRRect(box, Paint()..color = AppColors.surface);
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

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TruckPainter old) => old.over != over;
}
