/// What went wrong, in the few categories the UI actually reacts to.
enum ApiFailure {
  /// No connection, DNS failure, connection reset. The driver app queues;
  /// the shipper app offers a retry.
  network,

  /// The request reached nothing in time.
  timeout,

  /// 401. The token is gone or expired: sign in again.
  unauthorized,

  /// 403. Right token, wrong role or not the owner.
  forbidden,

  /// 404.
  notFound,

  /// 409. A state machine conflict, usually someone else moved first.
  conflict,

  /// 422 or 400. The body was rejected.
  validation,

  /// 5xx.
  server,

  unknown,
}

class ApiException implements Exception {
  const ApiException({
    required this.failure,
    required this.message,
    this.code,
    this.statusCode,
    this.details,
  });

  final ApiFailure failure;

  /// Human-readable, from the API's `error.message` when there was one.
  final String message;

  /// Machine code from the API, such as `quote_expired` or `illegal_transition`.
  final String? code;
  final int? statusCode;

  /// Field-level detail when the API sends it, for form errors.
  final Map<String, Object?>? details;

  bool get isRetryable =>
      failure == ApiFailure.network ||
      failure == ApiFailure.timeout ||
      failure == ApiFailure.server;

  static ApiFailure failureForStatus(int status) {
    if (status == 400 || status == 422) {
      return ApiFailure.validation;
    }
    if (status == 401) {
      return ApiFailure.unauthorized;
    }
    if (status == 403) {
      return ApiFailure.forbidden;
    }
    if (status == 404) {
      return ApiFailure.notFound;
    }
    if (status == 409) {
      return ApiFailure.conflict;
    }
    if (status >= 500) {
      return ApiFailure.server;
    }
    return ApiFailure.unknown;
  }

  @override
  String toString() => 'ApiException(${failure.name}, $statusCode, $code): $message';
}
