import 'package:movzi_app/core/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import 'local_image.dart';

/// Camera and gallery capture, in one place.
///
/// Photos are downscaled to 1600 px and JPEG-encoded at quality 80 before they
/// ever touch the network: a cheap Android phone produces 4 MB frames, and a
/// driver uploading four of them on a 3G connection would time out.
class PhotoPicker {
  const PhotoPicker();

  /// What the last attempt observed, in the closed set the API accepts. The
  /// driver never chooses this; it is recorded so the waiver stays auditable and
  /// so a field failure tells us which devices are broken.
  static String? lastFailure;

  static const int _maxWidth = 1600;
  static const int _quality = 80;

  Future<String?> pickFromCamera() => _pick(ImageSource.camera);

  Future<String?> pickFromGallery() => _pick(ImageSource.gallery);

  Future<String?> _pick(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        maxWidth: _maxWidth.toDouble(),
        imageQuality: _quality,
      );
      return file?.path;
    } on Object catch (error) {
      // A denied permission or a cancelled picker both land here; the caller
      // treats null as "nothing was captured" and keeps the screen usable. The
      // reason is kept because a waiver has to say what the phone did.
      final String text = error.toString();
      lastFailure = text.contains('access_denied') || text.contains('Permission')
          ? 'permission_denied'
          : text.contains('camera') || text.contains('Camera')
              ? 'no_camera'
              : 'capture_failed';
      return null;
    }
  }
}

/// One captured photo, tappable to remove. Used for load photos, KYC papers
/// and the proof of delivery, so all three look and behave the same.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    required this.path,
    this.onRemove,
    this.size = 88,
    this.label,
    this.onTap,
    super.key,
  });

  final String path;
  final VoidCallback? onRemove;
  final double size;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Material(
              color: AppColors.greenTint,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: localImage(
                  path,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
                    return Center(
                      child: Icon(
                        Icons.broken_image_rounded,
                        color: AppColors.inkMuted,
                        // The glyph alone says nothing to a screen reader, and
                        // the driver whose own photo failed needs the words.
                        semanticLabel: AppLocalizations.of(context).photoMissing,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (label != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: const Color(0xD90B3D2E),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs, vertical: AppSpacing.micro),
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.onDark,
                      ),
                ),
              ),
            ),
          if (onRemove != null)
            PositionedDirectional(
              top: 0,
              end: 0,
              // A quiet corner x, not a red badge: on a photo tile a red circle
              // reads as "this picture failed", not as "remove". The tap target
              // stays the full driver size.
              child: SizedBox.square(
                  dimension: AppSpacing.driverTouch,
                  child: IconButton(
                    tooltip: AppLocalizations.of(context).remove,
                    onPressed: onRemove,
                    icon: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        color: Color(0xCC0B3D2E),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, size: 14, color: AppColors.onDark),
                    ),
                  )),
            ),
        ],
      ),
    );
  }
}

/// The dashed "add a photo" slot next to the captured tiles.
class AddPhotoTile extends StatelessWidget {
  const AddPhotoTile({
    required this.onTap,
    required this.label,
    this.size = 88,
    this.icon = Icons.photo_camera_rounded,
    this.filled = false,
    super.key,
  });

  final VoidCallback onTap;
  final String label;
  final double size;
  final IconData icon;

  /// True once the slot has a photo: the tile then reads "retake".
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 60) * 3,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: filled ? AppColors.success : AppColors.divider,
                width: filled ? 2 : 1.4,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  filled ? Icons.check_circle_rounded : icon,
                  color: filled ? AppColors.success : AppColors.deepGreen,
                  size: 26,
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.inkMuted,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
