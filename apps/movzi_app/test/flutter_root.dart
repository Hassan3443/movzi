import 'dart:io';

String resolveFlutterRoot() {
  const String defined = String.fromEnvironment('FLUTTER_ROOT');
  final String env = Platform.environment['FLUTTER_ROOT'] ?? '';
  for (final String root in <String>[env, defined]) {
    if (root.isNotEmpty && Directory('$root/bin/cache').existsSync()) return root;
  }
  Directory dir = File(Platform.resolvedExecutable).parent;
  while (dir.parent.path != dir.path) {
    if (Directory('${dir.path}/bin/cache/artifacts/material_fonts').existsSync()) return dir.path;
    dir = dir.parent;
  }
  throw StateError('Set FLUTTER_ROOT to the Flutter SDK directory.');
}
