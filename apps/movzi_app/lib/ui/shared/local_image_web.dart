import 'package:movzi_app/core/material.dart';

/// Renders a captured photo from the `blob:` URL image_picker returns in the
/// browser, which the browser resolves like any other image source.
Widget localImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  return Image.network(path, fit: fit, errorBuilder: errorBuilder);
}
