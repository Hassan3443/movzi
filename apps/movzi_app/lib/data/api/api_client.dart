import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../../core/platform/local_file.dart';
import '../models/json_utils.dart';
import 'api_exception.dart';
import 'idempotency_key.dart';

/// Reads the current bearer token. A function rather than a value so a token
/// issued at sign-in is picked up by the client that already exists, without
/// rebuilding the object graph.
typedef TokenReader = String? Function();

/// One client for both apps. It owns transport, auth headers, idempotency
/// keys, timeouts and error translation; it knows nothing about screens.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required TokenReader token,
    this.onConnection,
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 20),
  })  : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _token = token,
        _http = httpClient ?? http.Client(),
        _timeout = timeout;

  /// Reports reachability only. HTTP refusals still mean we reached MOVZI.
  final void Function(bool reachable)? onConnection;
  final String _baseUrl;
  final TokenReader _token;
  final http.Client _http;
  final Duration _timeout;

  /// A client-supplied key so a retried mutation returns the first result
  /// instead of creating a second job. Drivers retry; this is required by
  /// SPEC.md section 7. The generation lives in [IdempotencyKey] because the
  /// obvious `nextInt(1 << 32)` throws on the web compiler.
  static String newIdempotencyKey() => IdempotencyKey.next();

  /// The API origin, without the `/api/v1` prefix: where uploaded files are served from.
  String get origin {
    final Uri base = Uri.parse(_baseUrl);
    return '${base.scheme}://${base.authority}';
  }

  /// Turns a server-relative path such as `/uploads/abc.png` into an absolute URL.
  ///
  /// Uploaded evidence is behind the API's auth, so an image widget needs both this and
  /// [authHeaders]: a bare relative path would be requested from the app itself, and with
  /// no token it would come back 401.
  String resolveMediaUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$origin${url.startsWith('/') ? url : '/$url'}';
  }

  /// Request headers that carry the bearer token, for loads that do not go through [get].
  Map<String, String> get authHeaders {
    final String? token = _token();
    return <String, String>{
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final String normalized = path.startsWith('/') ? path : '/$path';
    final Uri base = Uri.parse('$_baseUrl$normalized');
    if (query == null || query.isEmpty) {
      return base;
    }
    final Map<String, String> clean = <String, String>{};
    for (final MapEntry<String, String> entry in query.entries) {
      if (entry.value.isNotEmpty) {
        clean[entry.key] = entry.value;
      }
    }
    return base.replace(queryParameters: clean);
  }

  Map<String, String> _headers({bool json = true, String? idempotencyKey}) {
    final String? token = _token();
    return <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json; charset=utf-8',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
    };
  }

  Future<Map<String, Object?>> get(
    String path, {
    Map<String, String>? query,
  }) async {
    final Object? body = await getRaw(path, query: query);
    return readMap(body);
  }

  /// For list endpoints that may answer with a bare array or an envelope.
  Future<Object?> getRaw(String path, {Map<String, String>? query}) async {
    final Uri uri = _uri(path, query);
    try {
      final http.Response response =
          await _http.get(uri, headers: _headers()).timeout(_timeout);
      return _decode(response);
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The request timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(
        failure: ApiFailure.network,
        message: error.message,
      );
    }
  }

  Future<Map<String, Object?>> post(
    String path, {
    Map<String, Object?>? body,
    String? idempotencyKey,
    Map<String, String>? query,
  }) async {
    final Uri uri = _uri(path, query);
    try {
      final http.Response response = await _http
          .post(
            uri,
            headers: _headers(idempotencyKey: idempotencyKey),
            body: jsonEncode(body ?? const <String, Object?>{}),
          )
          .timeout(_timeout);
      return readMap(_decode(response));
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The request timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(failure: ApiFailure.network, message: error.message);
    }
  }

  Future<Map<String, Object?>> patch(
    String path, {
    Map<String, Object?>? body,
  }) async {
    final Uri uri = _uri(path);
    try {
      final http.Response response = await _http
          .patch(
            uri,
            headers: _headers(),
            body: jsonEncode(body ?? const <String, Object?>{}),
          )
          .timeout(_timeout);
      return readMap(_decode(response));
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The request timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(failure: ApiFailure.network, message: error.message);
    }
  }

  /// A whole preference replaced, not a field patched: the working areas are a
  /// list, and sending the list is how a removal is expressed.
  Future<Map<String, Object?>> put(
    String path, {
    Map<String, Object?>? body,
  }) async {
    final Uri uri = _uri(path);
    try {
      final http.Response response = await _http
          .put(
            uri,
            headers: _headers(),
            body: jsonEncode(body ?? const <String, Object?>{}),
          )
          .timeout(_timeout);
      return readMap(_decode(response));
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The request timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(failure: ApiFailure.network, message: error.message);
    }
  }

  /// Removing something the server keeps a row for anyway: a member from a
  /// company, a person's access. The answer is usually an envelope, and a
  /// 204 with no body is read as one.
  Future<Map<String, Object?>> delete(String path) async {
    final Uri uri = _uri(path);
    try {
      final http.Response response =
          await _http.delete(uri, headers: _headers()).timeout(_timeout);
      final Object? body = _decode(response);
      return body == null ? <String, Object?>{} : readMap(body);
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The request timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(failure: ApiFailure.network, message: error.message);
    }
  }

  /// Multipart for load photos, KYC papers and proof of delivery.
  ///
  /// The caller builds the files, because only it knows the field names the
  /// endpoint wants (`photos[]`, `idFront`, `signature`).
  Future<Map<String, Object?>> postMultipart(
    String path, {
    Map<String, String> fields = const <String, String>{},
    List<http.MultipartFile> files = const <http.MultipartFile>[],
    String? idempotencyKey,
  }) async {
    final Uri uri = _uri(path);
    try {
      final http.MultipartRequest request =
          http.MultipartRequest('POST', uri);
      request.headers.addAll(_headers(json: false, idempotencyKey: idempotencyKey));
      request.headers.remove('Content-Type');
      request.fields.addAll(fields);
      request.files.addAll(files);
      final http.StreamedResponse streamed =
          await _http.send(request).timeout(_timeout);
      final http.Response response = await http.Response.fromStream(streamed);
      return readMap(_decode(response));
    } on TimeoutException {
      onConnection?.call(false);
      throw const ApiException(
        failure: ApiFailure.timeout,
        message: 'The upload timed out.',
      );
    } on http.ClientException catch (error) {
      onConnection?.call(false);
      throw ApiException(failure: ApiFailure.network, message: error.message);
    }
  }

  /// Builds a multipart file from a photo the app captured.
  ///
  /// On mobile the path is a file on disk and http streams it from there. The
  /// browser has no filesystem: image_picker returns a `blob:` URL, so the
  /// bytes are read first and the part is built from memory. Every caller
  /// names a .jpg, so the content type is the one fromPath would have guessed.
  Future<http.MultipartFile> file(
    String field,
    String path, {
    String? filename,
  }) async {
    if (!kIsWeb) {
      return http.MultipartFile.fromPath(field, path, filename: filename);
    }
    final List<int> bytes = await readLocalFileBytes(path);
    return http.MultipartFile.fromBytes(
      field,
      bytes,
      filename: filename,
      contentType: _mediaType('image/jpeg'),
    );
  }

  /// A file from raw bytes, for the signature PNG drawn on screen.
  http.MultipartFile bytesFile(
    String field,
    List<int> bytes, {
    required String filename,
    String contentType = 'image/png',
  }) {
    return http.MultipartFile.fromBytes(
      field,
      bytes,
      filename: filename,
      contentType: _mediaType(contentType),
    );
  }

  static MediaType? _mediaType(String value) {
    // MultipartFile.contentType is package:http_parser's MediaType. http
    // depends on http_parser but does not re-export it, so it is a direct
    // dependency in pubspec.yaml.
    try {
      return MediaType.parse(value);
    } on FormatException {
      return null;
    }
  }

  Object? _decode(http.Response response) {
    onConnection?.call(true);
    final int status = response.statusCode;
    final String raw = utf8.decode(response.bodyBytes, allowMalformed: true);
    Object? decoded;
    if (raw.isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        decoded = null;
      }
    }
    if (status >= 200 && status < 300) {
      return decoded;
    }
    final Map<String, Object?> envelope = readMap(decoded);
    final Map<String, Object?> error = readMap(envelope['error']);
    throw ApiException(
      failure: ApiException.failureForStatus(status),
      message: readString(
        error['message'],
        fallback: readString(envelope['message'], fallback: 'Request failed ($status).'),
      ),
      code: readStringOrNull(error['code']),
      statusCode: status,
      details: error.isEmpty ? null : readMap(error['details']),
    );
  }

  void close() => _http.close();
}
