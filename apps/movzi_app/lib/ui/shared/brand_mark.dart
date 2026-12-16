import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The MOVZI mark: the same M the web app draws in its favicon, lime on the
/// deep green ground. Drawn as a path rather than loaded from an image so it
/// is on screen in the first frame, before any asset or font resolves.
class MovziMark extends StatelessWidget {
  const MovziMark({this.size = 84, this.color = AppColors.lime, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(color: color)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.color});

  final Color color;

  static const double _viewBox = 32;

  /// The favicon's path, point for point: two legs, the middle notch and the
  /// two arms of the M.
  static const List<Offset> _outline = <Offset>[
    Offset(8, 22),
    Offset(8, 10),
    Offset(11, 10),
    Offset(16, 17),
    Offset(21, 10),
    Offset(24, 10),
    Offset(24, 22),
    Offset(21, 22),
    Offset(21, 15),
    Offset(16, 22),
    Offset(11, 15),
    Offset(11, 22),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / _viewBox;
    final Path path = Path()
      ..moveTo(_outline.first.dx * scale, _outline.first.dy * scale);
    for (final Offset point in _outline.skip(1)) {
      path.lineTo(point.dx * scale, point.dy * scale);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
