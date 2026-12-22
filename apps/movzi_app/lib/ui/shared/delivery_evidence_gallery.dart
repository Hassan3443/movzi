import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import 'section_card.dart';
import '../../l10n/app_localizations.dart';

/// The delivery evidence, as a strip of photos that opens full size.
///
/// The screen used to draw a `Wrap` of thumbnails that did nothing when tapped:
/// the customer was asked to check that everything arrived, and given no way to
/// look at it. This is the same photos, sized to one row, with a viewer behind
/// them - pinch, swipe, a counter, and a retry when a photo fails to load.
class DeliveryEvidenceGallery extends StatelessWidget {
  const DeliveryEvidenceGallery({
    required this.title,
    required this.urls,
    required this.resolve,
    this.waivedNote,
    this.semanticLabel,
    super.key,
  });

  final String title;

  /// Absolute URLs as the API gave them; [resolve] turns one into what an image
  /// tag can actually fetch (a signed URL, no headers).
  final List<String> urls;
  final String Function(String url) resolve;

  /// Shown instead of the strip when the delivery was closed without photos.
  final Widget? waivedNote;

  final String? semanticLabel;

  static const double _thumb = 108;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final int count = urls.length;
    return SectionCard(
      title: title,
      trailing: count == 0
          ? null
          : Text(
              l10n.deliveryPhotosCount('$count'),
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (waivedNote != null) waivedNote!,
          if (count > 0)
            SizedBox(
              height: _thumb,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: count,
                separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
                itemBuilder: (BuildContext context, int index) {
                  return _Thumb(
                    url: resolve(urls[index]),
                    semanticLabel: semanticLabel ?? title,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => PhotoViewer(
                          urls: urls.map(resolve).toList(growable: false),
                          initialIndex: index,
                          title: title,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url, required this.onTap, this.semanticLabel});

  final String url;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: SizedBox.square(
            dimension: DeliveryEvidenceGallery._thumb,
            child: EvidenceImage(url: url, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

/// One evidence photo: a placeholder while it loads, a stated failure when it
/// cannot be fetched, and a retry that actually refetches.
class EvidenceImage extends StatefulWidget {
  const EvidenceImage({
    required this.url,
    this.fit = BoxFit.contain,
    this.onDark = false,
    super.key,
  });

  final String url;
  final BoxFit fit;

  /// Inside the viewer the background is black, so the failure text has to be
  /// readable on it.
  final bool onDark;

  @override
  State<EvidenceImage> createState() => _EvidenceImageState();
}

class _EvidenceImageState extends State<EvidenceImage> {
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Image.network(
      widget.url,
      key: ValueKey<int>(_attempt),
      fit: widget.fit,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: l10n.proofPhotos,
      loadingBuilder: (BuildContext context, Widget child, ImageChunkEvent? progress) {
        if (progress == null) return child;
        return ColoredBox(
          color: AppColors.greenTint,
          child: Center(
            child: SizedBox.square(
              dimension: AppSpacing.iconMd,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return ColoredBox(
          color: widget.onDark ? AppColors.ink : AppColors.greenTint,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.image_not_supported_outlined,
                  semanticLabel: l10n.photoMissing,
                  color: widget.onDark ? AppColors.onDarkMuted : AppColors.inkMuted,
                ),
                const SizedBox(height: AppSpacing.xxs),
                TextButton(
                  onPressed: () => setState(() => _attempt++),
                  child: Text(
                    l10n.retry,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: widget.onDark ? AppColors.onDark : AppColors.deepGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One photo, full size: pinch to zoom, swipe between the rest, and a counter
/// that says which one you are looking at.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({
    required this.urls,
    required this.initialIndex,
    required this.title,
    super.key,
  });

  final List<String> urls;
  final int initialIndex;
  final String title;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(
        backgroundColor: AppColors.ink,
        foregroundColor: AppColors.onDark,
        title: Text(
          '${_index + 1} / ${widget.urls.length}',
          style: const TextStyle(color: AppColors.onDark),
        ),
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.urls.length,
        onPageChanged: (int i) => setState(() => _index = i),
        itemBuilder: (BuildContext context, int i) => InteractiveViewer(
          maxScale: 4,
          child: Center(
            child: EvidenceImage(url: widget.urls[i], onDark: true),
          ),
        ),
      ),
    );
  }
}
