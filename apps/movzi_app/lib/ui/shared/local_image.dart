/// A photo the app captured, rendered from wherever this platform keeps it.
///
/// Mobile reads a path on disk with `dart:io`; the browser reads the `blob:`
/// URL image_picker returns. Screens call [localImage] instead of
/// `Image.file`, so no widget imports `dart:io` and the web build never
/// compiles against it.
library;

export 'local_image_io.dart' if (dart.library.js_interop) 'local_image_web.dart';
