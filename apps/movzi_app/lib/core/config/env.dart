/// Build-time configuration. Values come from `--dart-define` or
/// `--dart-define-from-file=.env` (see .env.example). Nothing secret lives
/// here: the client never holds an API key, only a user bearer token.
abstract final class Env {
  /// Base path of the API, including `/api/v1`.
  ///
  /// Default targets the Android emulator's host loopback, which is where a
  /// developer runs the backend locally. A physical device needs the machine's
  /// LAN address: `--dart-define=MOVZI_API_BASE_URL=http://192.168.1.20:4000/api/v1`.
  static const String apiBaseUrl = String.fromEnvironment(
    'MOVZI_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api/v1',
  );

  /// The same host without the `/api/v1` suffix: the origin that serves the
  /// receipt pages and the demo site. Derived, so one build-time value sets both.
  static final String webBaseUrl = apiBaseUrl.endsWith('/api/v1')
      ? apiBaseUrl.substring(0, apiBaseUrl.length - '/api/v1'.length)
      : apiBaseUrl;

  /// True against a backend started with MOVZI_DEV=1. In that mode the OTP
  /// endpoint returns `devCode`, and the sign-in screen fills it in so a
  /// reviewer can get in without an SMS gateway.
  static const bool isDev = bool.fromEnvironment('MOVZI_DEV', defaultValue: false);

  /// How often the driver app retries queued work while it believes it is
  /// offline. Deliberately slow: a van on a motorway does not need a request
  /// every second, and a tight loop drains a cheap phone's battery.
  static const Duration offlineRetryInterval = Duration(seconds: 20);

  /// A tracking ping older than this is dropped instead of uploaded, because
  /// a stale pin on the shipper's map is worse than a gap in the line.
  static const Duration stalePingCutoff = Duration(minutes: 10);
}
