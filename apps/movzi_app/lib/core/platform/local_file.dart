/// Access to a file the app captured, without importing `dart:io` on the web.
///
/// On mobile image_picker returns a real path in the app cache and `dart:io`
/// reads it. A browser has no filesystem: the same picker returns a `blob:`
/// URL, and only the browser's own loader can read that. Both builds expose
/// the same two operations, so nothing above this file has to know which one
/// it is running on.
library;

export 'local_file_io.dart' if (dart.library.js_interop) 'local_file_web.dart';
