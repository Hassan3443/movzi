import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// MOVZI Driver: a separate install, not a mode of the customer app.
///
///   flutter run -t lib/main_driver.dart --dart-define=MOVZI_PRODUCT=driver
///   flutter build apk --flavor driver -t lib/main_driver.dart \
///     --dart-define=MOVZI_PRODUCT=driver
///
/// The build refuses a customer or operations account (see WrongAppScreen), and
/// the server refuses a driver token on every customer route either way.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MovziApp(isDriver: true)));
}
