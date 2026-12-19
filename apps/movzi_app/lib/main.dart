import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// MOVZI. One app for customers, drivers and the operations team: the account's
/// role decides which surface opens after sign-in, so an install is the whole
/// product rather than one slice of it.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MovziApp()));
}
