import 'dart:io';

import 'package:movzi_app/core/material.dart';

/// Renders a captured photo from a path on the device.
Widget localImage(
  String path, {
  BoxFit fit = BoxFit.cover,
  ImageErrorWidgetBuilder? errorBuilder,
}) {
  return Image.file(File(path), fit: fit, errorBuilder: errorBuilder);
}
