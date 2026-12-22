import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// MOVZI for customers and businesses. This is the app Hassan's phone installs
/// as "MOVZI"; the driver app is a separate install built from
/// `lib/main_driver.dart` with `--dart-define=MOVZI_PRODUCT=driver`.
///
///   flutter run -t lib/main_customer.dart --dart-define=MOVZI_PRODUCT=customer
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MovziApp(isDriver: false)));
}
