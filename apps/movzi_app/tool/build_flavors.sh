#!/usr/bin/env bash
# The two installable MOVZI apps, from one Flutter project.
#
#   ./tool/build_flavors.sh customer   -> build/app/outputs/flutter-apk/app-customer-release.apk
#   ./tool/build_flavors.sh driver     -> build/app/outputs/flutter-apk/app-driver-release.apk
#
# Both can be installed on the same phone: the driver flavor carries the
# applicationId suffix .driver and its own name and icon. The Dart entry point
# and MOVZI_PRODUCT are passed here because Gradle cannot choose a Dart target,
# and the product constant is what stops the driver build opening a customer
# account (and the other way round).
set -euo pipefail
flavor="${1:-customer}"
case "$flavor" in
  customer) target=lib/main_customer.dart ;;
  driver)   target=lib/main_driver.dart ;;
  *) echo "usage: $0 [customer|driver]" >&2; exit 2 ;;
esac
exec flutter build apk --flavor "$flavor" -t "$target" \
  --dart-define=MOVZI_PRODUCT="$flavor"
