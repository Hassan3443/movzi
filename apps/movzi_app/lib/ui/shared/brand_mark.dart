import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';

/// The MOVZI mark, from the brand's own artwork.
///
/// The lime file is the mark as it is drawn on the deep-green ground; the white
/// file is the same shape for surfaces where the lime would not read. Both are
/// keyed PNGs from the brand pack, not traced paths - an earlier version of this
/// widget redrew the M as a path, which was a placeholder standing in for the
/// real thing.
class MovziMark extends StatelessWidget {
  const MovziMark({this.size = 84, this.color = AppColors.lime, super.key});

  final double size;
  final Color color;

  /// The mark's own aspect ratio, so the image is never stretched to a square.
  static const double _aspect = 999 / 905;

  @override
  Widget build(BuildContext context) {
    final bool lime = color == AppColors.lime;
    return SizedBox(
      width: size * _aspect,
      height: size,
      child: Image.asset(
        lime ? 'assets/brand/mark_lime.png' : 'assets/brand/mark_white.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// The MOVZI wordmark, white with the lime accent on the Z, for the places that
/// want the name rather than the mark.
class MovziWordmark extends StatelessWidget {
  const MovziWordmark({this.height = 24, super.key});

  final double height;

  static const double _aspect = 1203 / 245;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * _aspect,
      height: height,
      child: Image.asset(
        'assets/brand/wordmark_white.png',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
      ),
    );
  }
}
