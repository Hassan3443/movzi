import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// Holds the strokes drawn on [SignaturePad] and turns them into a PNG the
/// proof-of-delivery endpoint accepts.
class SignatureController extends ChangeNotifier {
  final List<List<Offset>> _strokes = <List<Offset>>[];

  List<List<Offset>> get strokes => List<List<Offset>>.unmodifiable(_strokes);

  bool get isEmpty => _strokes.isEmpty;

  bool get isSigned => _strokes.any((List<Offset> stroke) => stroke.length > 1);

  void startStroke(Offset point) {
    _strokes.add(<Offset>[point]);
    notifyListeners();
  }

  void extendStroke(Offset point) {
    if (_strokes.isEmpty) {
      return;
    }
    _strokes.last.add(point);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  /// White ground, black ink, 3x scale. The receiver's finger is the pen, so
  /// the stroke is thick and the canvas is the full width of the phone.
  Future<Uint8List?> toPng({required Size size, double pixelRatio = 3}) async {
    if (size.width <= 0 || size.height <= 0) {
      return null;
    }
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.scale(pixelRatio);
    final Rect area = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(area, Paint()..color = const Color(0xFFFFFFFF));
    final Paint ink = Paint()
      ..color = const Color(0xFF10241C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final List<Offset> stroke in _strokes) {
      if (stroke.isEmpty) {
        continue;
      }
      final Path path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      if (stroke.length == 1) {
        path.addOval(Rect.fromCircle(center: stroke.first, radius: 1.6));
      } else {
        for (int i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
      }
      canvas.drawPath(path, ink);
    }
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(
      (size.width * pixelRatio).round(),
      (size.height * pixelRatio).round(),
    );
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data?.buffer.asUint8List();
  }
}

/// The signing surface. Big, bordered, and it takes the whole drag: no
/// scroll view above it, because a scroll would eat the signature.
class SignaturePad extends StatefulWidget {
  const SignaturePad({
    required this.controller,
    this.height = 180,
    super.key,
  });

  final SignatureController controller;
  final double height;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.deepGreen, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (DragStartDetails details) {
          widget.controller.startStroke(details.localPosition);
        },
        onPanUpdate: (DragUpdateDetails details) {
          widget.controller.extendStroke(details.localPosition);
        },
        onPanEnd: (DragEndDetails details) {
          widget.controller.extendStroke(Offset.zero);
        },
        child: CustomPaint(
          painter: _SignaturePainter(controller: widget.controller),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter({required this.controller}) : super(repaint: controller);

  final SignatureController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final List<Offset> stroke in controller.strokes) {
      if (stroke.isEmpty) {
        continue;
      }
      final Path path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (int i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, ink);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
