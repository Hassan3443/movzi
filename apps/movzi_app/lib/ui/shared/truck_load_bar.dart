import 'package:movzi_app/core/material.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import 'vehicle_class_icon.dart';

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
    required this.volumeCapacityM3,
    required this.weightKg,
    required this.payloadKg,
    required this.over,
    required this.arabic,
    this.caption,
    this.vehicleCode,
    super.key,
  });

  final double volumePct;
  final double weightPct;
  final double volumeM3;
  final double volumeCapacityM3;
  final double weightKg;
  final double payloadKg;
  final bool over;
  final bool arabic;
  final String? caption;
  final String? vehicleCode;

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
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                caption!,
                style: theme.textTheme.labelMedium?.copyWith(color: AppColors.inkMuted),
              ),
            ),
          // Two measurements, two bars, each with its own label and its own
          // reading. One bar with a percentage and the weight as a line under it
          // let a customer think 60% was the whole load, and the weight - the
          // number that decides whether the van is overloaded - had no bar at all.
          _LoadMeter(
            label: arabic ? 'الحجم' : 'Volume',
            value: arabic
                ? '${_n(volumeM3)} من ${_n(volumeCapacityM3)} متر مكعب'
                : '${_n(volumeM3)} of ${_n(volumeCapacityM3)} cubic metres',
            pct: volumePct,
            arabic: arabic,
            theme: theme,
          ),
          const SizedBox(height: AppSpacing.sm),
          _LoadMeter(
            label: arabic ? 'الوزن' : 'Weight',
            value: arabic
                ? '${weightKg.round()} من ${payloadKg.round()} كجم'
                : '${weightKg.round()} of ${payloadKg.round()} kg',
            pct: weightPct,
            arabic: arabic,
            theme: theme,
          ),
          const SizedBox(height: AppSpacing.xs),
          if (vehicleCode == 'V0' || vehicleCode == 'V4')
            // Loosen the stretched column's width so the icon stays 88 x 88.
            Center(child: VehicleClassIcon(code: vehicleCode!, size: 88))
          else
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
                            textDirection:
                                arabic ? TextDirection.rtl : TextDirection.ltr,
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

  /// The volume inside the cargo box: the number alone. The bundled Arabic
  /// font has no superscript three, so the unit printed as a box, and the
  /// spelled-out unit does not fit the cargo block. The meter directly above
  /// carries the unit for both languages.
  String _volumeLabel() {
    return MoneyFormat.volume(volumeM3);
  }
}

class _TruckPainter extends CustomPainter {
  _TruckPainter({required this.over});

  final bool over;

  /// The drawing's own coordinate space. The widget scales it to the space it is given.
  static const double canvasWidth = 320;
  static const double canvasHeight = 152;

  /// The bed of the pickup: the side panel seen from the pavement. The load is
  /// laid out inside this rect, so the fill can never escape the drawing.
  static const Rect _box = Rect.fromLTWH(120, 60, 192, 60);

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
    final Paint body = Paint()..color = AppColors.offWhite;

    // A ربع نقل, drawn from the side: the small flat-bed pickup the light class
    // actually is, with the cab at the front and an open bed behind it. The
    // generic box truck that used to be here drew a vehicle the customer never
    // sees, on the one screen where the drawing has to say "your sofa fits".
    final Path cab = Path()
      ..moveTo(26, 120)
      ..lineTo(26, 94)
      ..lineTo(36, 76)
      ..lineTo(64, 60)
      ..lineTo(116, 60)
      ..lineTo(116, 120)
      ..close();
    canvas.drawPath(cab, body);
    canvas.drawPath(cab, stroke);

    // Windscreen and door: the two lines that make the shape read as a cab
    // rather than as a box with a slope.
    final Path window = Path()
      ..moveTo(40, 92)
      ..lineTo(52, 74)
      ..lineTo(72, 64)
      ..lineTo(110, 64)
      ..lineTo(110, 92)
      ..close();
    canvas.drawPath(window, Paint()..color = AppColors.divider);
    canvas.drawLine(
      const Offset(86, 94),
      const Offset(86, 118),
      Paint()
        ..color = AppColors.divider
        ..strokeWidth = 2,
    );

    // The bed: the load itself is a widget above this painter, and the volume is
    // a Text inside it.
    final RRect bed = RRect.fromRectAndRadius(_box, const Radius.circular(4));
    canvas.drawRRect(bed, Paint()..color = AppColors.surface);
    canvas.drawRRect(bed, stroke);

    // Wheels and ground.
    final Paint tyre = Paint()..color = AppColors.ink;
    final Paint hub = Paint()..color = AppColors.surface;
    for (final double cx in <double>[64, 252]) {
      canvas.drawCircle(Offset(cx, 126), 14, tyre);
      canvas.drawCircle(Offset(cx, 126), 5, hub);
    }
    canvas.drawLine(
      const Offset(12, 142),
      const Offset(308, 142),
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

/// One measurement: what it is, what it reads, and how full it is. The two
/// meters in the card are deliberately identical in shape so the volume and the
/// weight can be compared at a glance instead of one being a bar and the other a
/// sentence.
class _LoadMeter extends StatelessWidget {
  const _LoadMeter({
    required this.label,
    required this.value,
    required this.pct,
    required this.arabic,
    required this.theme,
  });

  final String label;
  final String value;
  final double pct;
  final bool arabic;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final bool over = pct > 100;
    final Color ink = over ? AppColors.danger : AppColors.deepGreen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(label,
                style: theme.textTheme.labelMedium?.copyWith(color: AppColors.inkMuted)),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(value,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
            ),
            Text(
              _reading(),
              style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800, color: ink),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (pct.clamp(0, 100).toDouble()) / 100,
            minHeight: 6,
            backgroundColor: AppColors.divider,
            valueColor: AlwaysStoppedAnimation<Color>(ink),
          ),
        ),
      ],
    );
  }
}

String _n(double v) => MoneyFormat.volume(v);

extension on _LoadMeter {
  /// The share of the capacity this measurement uses. A whole number is printed
  /// whole (60%); anything else keeps one decimal and is marked approximate
  /// (10.7% تقريبًا), because rounding 10.7 up to 11 would overstate a load the
  /// class was chosen to carry.
  String _reading() {
    final double rounded = pct.roundToDouble();
    if ((pct - rounded).abs() < 0.05) {
      return '${rounded.toInt()}%';
    }
    final String shown = '${pct.toStringAsFixed(1)}%';
    return arabic ? '$shown تقريبًا' : 'about $shown';
  }
}
