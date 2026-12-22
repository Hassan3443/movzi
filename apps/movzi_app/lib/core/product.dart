/// Which of the three MOVZI products this build is.
///
/// One codebase, three installs. The customer app and the driver app are the
/// same Flutter project compiled twice with different application ids, names,
/// icons and this constant; operations is the same project built for the web.
///
/// The constant is a build-time value, not a runtime setting: a driver install
/// cannot be talked into showing the customer's booking screens by a stored
/// preference, because the code for the guard is the only thing that decides,
/// and the server refuses the calls either way.
///
///     flutter build apk --flavor customer -t lib/main_customer.dart \
///       --dart-define=MOVZI_PRODUCT=customer
///     flutter build apk --flavor driver   -t lib/main_driver.dart \
///       --dart-define=MOVZI_PRODUCT=driver
enum MovziProduct {
  /// The customer application: personal bookings and business workspaces.
  customer,

  /// The driver application: the board, the active job, the wallet.
  driver,

  /// Operations, desktop-first on the web.
  operations,
}

class Product {
  const Product._();

  static const String _raw = String.fromEnvironment('MOVZI_PRODUCT', defaultValue: 'customer');

  /// Set only by tests, to render a build of another product without compiling
  /// one. Null in every shipped build, where the constant decides.
  static MovziProduct? debugOverride;

  static MovziProduct get current {
    if (debugOverride != null) return debugOverride!;
    switch (_raw) {
      case 'driver':
        return MovziProduct.driver;
      case 'operations':
        return MovziProduct.operations;
      case 'customer':
      default:
        return MovziProduct.customer;
    }
  }

  static bool get isDriverApp => current == MovziProduct.driver;
  static bool get isCustomerApp => current == MovziProduct.customer;
  static bool get isOpsApp => current == MovziProduct.operations;

  /// What the build calls itself, for a title and for the one screen that tells
  /// someone they opened the wrong app.
  static String get appName {
    switch (current) {
      case MovziProduct.driver:
        return 'MOVZI Driver';
      case MovziProduct.operations:
        return 'MOVZI Operations';
      case MovziProduct.customer:
        return 'MOVZI';
    }
  }

  /// The application id the store and the phone see. Kept here as well as in
  /// the Gradle flavors so a reader of the Dart side can see the separation
  /// without opening the Android project.
  static String get applicationId {
    switch (current) {
      case MovziProduct.driver:
        return 'com.example.movzi_app.driver';
      case MovziProduct.operations:
        return 'com.example.movzi_app.ops';
      case MovziProduct.customer:
        return 'com.example.movzi_app';
    }
  }
}
