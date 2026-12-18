import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// MOVZI, the reviewer's entry point. It is the same app: sign in with an ops
/// account and the queue of drivers waiting for their papers appears, because
/// the account decides the surface. Run with:
///   flutter run -t lib/main_ops.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MovziApp()));
}
