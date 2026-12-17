import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The MOVZI mark, from the brand's own vector artwork.
///
/// The mark is lime with a white truck; the dark variant is the same mark with
/// the truck in dark ink, for light surfaces where white would vanish. Those
/// are the only two inks the artwork has, so the widget never recolours it -
/// it picks the file that belongs on the surface.
class MovziMark extends StatelessWidget {
  const MovziMark({this.size = 84, this.color = AppColors.lime, super.key});

  final double size;
  final Color color;

  /// The mark's own aspect ratio, so the image is never stretched to a square.
  static const double _aspect = 1024 / 927;

  @override
  Widget build(BuildContext context) {
    final bool onDark = color == AppColors.lime;
    return SizedBox(
      width: size * _aspect,
      height: size,
      child: Image.asset(
        onDark ? 'assets/brand/mark.png' : 'assets/brand/mark_dark.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: false,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// The MOVZI lockup as one image: the mark and the wordmark at the ratio the
/// brand's own vector uses (353.01 : 100), so it is scaled by height only.
///
/// Built for a dark ground - the wordmark in it is white - so it belongs in a
/// header on the deep green, not on a light surface.
class MovziLockup extends StatelessWidget {
  const MovziLockup({this.height = 40, super.key});

  final double height;

  static const double _aspect = 353.01 / 100;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * _aspect,
      height: height,
      child: Image.asset(
        'assets/brand/lockup_horizontal.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: false,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// The full MOVZI lockup: the mark above the wordmark with the lime Z.
class MovziWordmark extends StatelessWidget {
  const MovziWordmark({this.height = 64, super.key});

  final double height;

  static const double _aspect = 2414 / 2396;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * _aspect,
      height: height,
      child: Image.asset(
        'assets/brand/lockup.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: false,
        excludeFromSemantics: true,
      ),
    );
  }
}
