import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// MOVZI for the reviewer: the queue of drivers waiting for their papers to be
/// looked at, and the two decisions on each. Run with:
///   flutter run -t lib/main_ops.dart
///
/// It shares the app root with the other two entry points, so sign-in, locale
/// and the theme cannot drift; only the home surface differs, and the server
/// decides who may see anything behind it.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MovziApp(isDriver: false, isOps: true)));
}
