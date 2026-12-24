import 'dart:math' as math;

import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// Side profiles share a baseline and mirror together in RTL.
class VehicleClassIcon extends StatelessWidget {
  const VehicleClassIcon({
    required this.code,
    this.size = 28,
    this.color,
    super.key,
  });

  final String code;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Transform.flip(
        flipX: Directionality.of(context) == TextDirection.rtl,
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _TruckPainter(
              spec: _specFor(code),
              color: color ?? AppColors.deepGreen,
            ),
          ),
        ));
  }
}

class _TruckSpec {
  const _TruckSpec({
    this.tricycle = false,
    required this.boxTop,
    required this.boxLeft,
    required this.boxRight,
    required this.cabRight,
    required this.wheels,
  });

  final bool tricycle;
  final double boxTop;
  final double boxLeft;
  final double boxRight;
  final double cabRight;
  final List<double> wheels;
}

_TruckSpec _specFor(String code) {
  switch (code) {
    case 'V0':
      return const _TruckSpec(
        tricycle: true,
        boxTop: 10, boxLeft: 2, boxRight: 15, cabRight: 25,
        wheels: <double>[8, 26],
      );
    case 'V4':
      return const _TruckSpec(
        boxTop: 12, boxLeft: 1, boxRight: 16, cabRight: 31,
        wheels: <double>[6, 25],
      );
    case 'V2':
      return const _TruckSpec(
        boxTop: 6,
        boxLeft: 2.5,
        boxRight: 17.5,
        cabRight: 29,
        wheels: <double>[7, 24],
      );
    case 'V3':
      return const _TruckSpec(
        boxTop: 2.8,
        boxLeft: 0.6,
        boxRight: 20,
        cabRight: 31.4,
        wheels: <double>[5, 19.5, 26.5],
      );
    default:
      return const _TruckSpec(
        boxTop: 9,
        boxLeft: 5,
        boxRight: 15,
        cabRight: 26,
        wheels: <double>[9, 21.5],
      );
  }
}

/// Paints on a 32 by 24 grid so the three classes share one cab and one
/// ground line, and only the box grows between them.
class _TruckPainter extends CustomPainter {
  _TruckPainter({required this.spec, required this.color});

  final _TruckSpec spec;
  final Color color;

  static const double _viewWidth = 32;
  static const double _viewHeight = 24;
  static const double _floor = 18;
  static const double _chassisTop = 15.8;
  static const double _chassisBottom = 18.4;
  static const double _gap = 1.5;
  static const double _cabHeight = 7.5;
  static const double _windshieldRun = 5.2;
  static const double _wheelY = 19.6;
  static const double _wheelRadius = 2.5;
  static const double _rimWidth = 1.7;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(size.width / _viewWidth, size.height / _viewHeight);
    final Paint body = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    final double cabLeft = spec.boxRight + _gap;
    const double cabTop = _floor - _cabHeight;

    canvas.save();
    canvas.translate(
      (size.width - _viewWidth * scale) / 2,
      (size.height - _viewHeight * scale) / 2,
    );
    canvas.scale(scale);

    canvas.drawRRect(
      RRect.fromLTRBR(
        spec.boxLeft,
        _chassisTop,
        spec.cabRight,
        _chassisBottom,
        const Radius.circular(0.9),
      ),
      body,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        spec.boxLeft,
        spec.boxTop,
        spec.boxRight,
        _floor,
        const Radius.circular(1.1),
      ),
      body,
    );
    if (spec.tricycle) {
      final Paint frame = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = color;
      canvas.drawLine(const Offset(21, 7), const Offset(26, 19), frame);
      canvas.drawLine(const Offset(18, 7), const Offset(22, 7), frame);
      canvas.drawLine(const Offset(16, 13), const Offset(20, 13), frame);
      canvas.drawLine(const Offset(18, 13), const Offset(18, 17), frame);
    } else {
      final Path cab = Path()
        ..moveTo(cabLeft, cabTop)
        ..lineTo(spec.cabRight - 6.4, cabTop)
        ..lineTo(spec.cabRight, cabTop + _windshieldRun)
        ..lineTo(spec.cabRight, _floor)
        ..lineTo(cabLeft, _floor)
        ..close();
      canvas.drawPath(cab, body);
    }

    final Paint rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _rimWidth
      ..color = color;
    for (final double x in spec.wheels) {
      canvas.drawCircle(Offset(x, _wheelY), _wheelRadius, rim);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TruckPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.spec != spec;
}
