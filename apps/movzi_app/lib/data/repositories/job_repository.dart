import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../models/appeal.dart';
import '../models/job.dart';
import '../models/json_utils.dart';
import '../models/paginated.dart';
import '../models/proof.dart';
import '../models/rating.dart';
import '../models/requests.dart';

class JobRepository {
  JobRepository(this._api);

  final ApiClient _api;

  Future<Job> createJob(CreateJobBody body, {String? idempotencyKey}) async {
    final Map<String, Object?> json = await _api.post(
      '/jobs',
      body: body.toJson(),
      idempotencyKey: idempotencyKey ?? ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(json));
  }

  /// Role-scoped on the server: a shipper gets their jobs, a driver gets
  /// offered plus assigned. The client never filters by role itself.
  Future<Paginated<Job>> listJobs({
    String? status,
    String? cursor,
    int limit = 20,
  }) async {
    final Object? body = await _api.getRaw('/jobs', query: <String, String>{
      if (status != null && status.isNotEmpty) 'status': status,
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      'limit': limit.toString(),
    });
    // The jobs feed is `{ jobs: [...], nextCursor }`, not `{ items: [...] }`.
    return Paginated.fromAny<Job>(body, Job.fromJson, itemsKey: 'jobs');
  }

  Future<Job> getJob(String jobId) async {
    final Map<String, Object?> body = await _api.get('/jobs/$jobId');
    return Job.fromJson(_unwrapJob(body));
  }

  Future<Job> accept(String jobId) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/accept',
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  Future<Job> bid(String jobId, int amount) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/bid',
      body: BidBody(amount: amount).toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// Only the assigned driver may advance, and only to the next transport
  /// state. The server answers 409 for anything else, which the UI surfaces
  /// as "someone else moved this first".
  Future<Job> advance(String jobId, JobStatus to) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/advance',
      body: AdvanceBody(to).toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// Records that the goods went back to the pickup after a cancellation.
  Future<Job> recordReturn(String jobId, {String? note}) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/return',
      body: <String, Object?>{if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  Future<Map<String, Object?>> cancellationPreview(String jobId) =>
      _api.get('/jobs/$jobId/cancel-preview');

  Future<Job> cancel(String jobId, String reason) => cancelQuoted(jobId, reason, null);

  Future<Job> cancelQuoted(String jobId, String reason, String? revision) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/cancel',
      body: <String, Object?>{...CancelBody(reason: reason).toJson(), if (revision != null) 'revision': revision},
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// The customer's own confirmation that the goods arrived. The driver's POD
  /// closes the move; this records the other party's word that the delivery was
  /// accepted. Idempotent server-side: a second call returns the same job and
  /// writes nothing.
  Future<Job> confirmReceipt(String jobId) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/confirm-receipt',
      body: const <String, Object?>{},
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// Raises a dispute: the shipper's sentence is required, the photos are not.
  /// The job moves to `disputed` server-side, so both sides stop treating it as
  /// a normal move until ops resolves it.
  Future<Job> raiseDispute({
    required String jobId,
    required String reason,
    String? category,
    List<String> photoPaths = const <String>[],
  }) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[
      for (int i = 0; i < photoPaths.length; i++)
        await _api.file('photos', photoPaths[i], filename: 'dispute-$i.jpg'),
    ];
    final Map<String, Object?> body = await _api.postMultipart(
      '/jobs/$jobId/dispute',
      fields: <String, String>{
        'reason': reason,
        if (category != null && category.isNotEmpty) 'category': category,
      },
      files: files,
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// The appeal state of a resolved complaint: whether this customer may appeal,
  /// how long is left, and what happened to an appeal already raised.
  Future<AppealState> appealState(String jobId) async {
    final Map<String, Object?> body = await _api.get('/jobs/$jobId/appeal');
    return AppealState.fromJson(body);
  }

  /// Appeals a decided complaint. The reason is required; photos are not.
  Future<AppealState> appeal({
    required String jobId,
    required String reason,
    List<String> photoPaths = const <String>[],
  }) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[
      for (int i = 0; i < photoPaths.length; i++)
        await _api.file('photos', photoPaths[i], filename: 'appeal-$i.jpg'),
    ];
    final Map<String, Object?> body = await _api.postMultipart(
      '/jobs/$jobId/appeal',
      fields: <String, String>{'reason': reason},
      files: files,
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return AppealState.fromJson(body);
  }

  /// One tracking ping. The caller supplies the key so a queued ping retried
  /// after a reconnection cannot be appended twice.
  Future<void> postLocation(
    String jobId,
    LocationPingBody body, {
    String? idempotencyKey,
  }) async {
    await _api.post(
      '/jobs/$jobId/location',
      body: body.toJson(),
      idempotencyKey: idempotencyKey,
    );
  }

  Future<List<JobLocation>> track(String jobId) async {
    final Object? body = await _api.getRaw('/jobs/$jobId/track');
    return Paginated.fromAny<JobLocation>(body, JobLocation.fromJson, itemsKey: 'points').items;
  }

  /// Verifies the receiver's 4-digit code. The API answers 422 on a mismatch,
  /// which arrives here as an ApiException with failure validation.
  Future<bool> verifyPodOtp(String jobId, String code) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/pod/otp',
      body: PodOtpBody(code: code).toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    return readBool(body['ok'], fallback: true);
  }

  /// Submits the proof: 1 to 4 photos, the signature PNG, and the position it
  /// was taken at. The API refuses it outside 500 m of the dropoff zone.
  Future<Job> submitPod({
    required String jobId,
    required List<String> photoPaths,
    required List<int> signaturePng,
    required double lat,
    required double lng,
    required DateTime capturedAt,
    bool photosWaived = false,
    String? waiverReason,
    String? idempotencyKey,
  }) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[];
    for (final String path in photoPaths) {
      files.add(await _api.file('photos', path, filename: 'pod.jpg'));
    }
    files.add(
      _api.bytesFile('signature', signaturePng, filename: 'signature.png'),
    );
    final Map<String, Object?> body = await _api.postMultipart(
      '/jobs/$jobId/pod',
      fields: <String, String>{
        'lat': lat.toStringAsFixed(6),
        'lng': lng.toStringAsFixed(6),
        // The moment of capture, not the moment of upload: the API refuses a
        // replayed proof that arrives more than two hours after capture.
        'capturedAt': capturedAt.toUtc().toIso8601String(),
        // The driver's own statement that this phone cannot take the picture.
        // The server records it on the job rather than accepting a silent gap.
        if (photosWaived) 'waivedPhotos': 'true',
        if (photosWaived && waiverReason != null) 'waiverReason': waiverReason,
      },
      files: files,
      idempotencyKey: idempotencyKey ?? ApiClient.newIdempotencyKey(),
    );
    return Job.fromJson(_unwrapJob(body));
  }

  /// The goods at pickup: the baseline the proof of delivery checks for. The
  /// API refuses it outside the pickup geofence, and refuses it late unless it
  /// is a queued capture replayed within the grace window.
  Future<void> submitConditionPhotos({
    required String jobId,
    required List<String> photoPaths,
    required double lat,
    required double lng,
    required DateTime capturedAt,
    String? idempotencyKey,
  }) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[];
    for (final String path in photoPaths) {
      files.add(await _api.file('photos', path, filename: 'condition.jpg'));
    }
    await _api.postMultipart(
      '/jobs/$jobId/condition',
      fields: <String, String>{
        'lat': lat.toStringAsFixed(6),
        'lng': lng.toStringAsFixed(6),
        'capturedAt': capturedAt.toUtc().toIso8601String(),
      },
      files: files,
      idempotencyKey: idempotencyKey ?? ApiClient.newIdempotencyKey(),
    );
  }

  Future<JobRating> rate(
    String jobId, {
    required int stars,
    required List<String> tags,
    String? comment,
  }) async {
    final Map<String, Object?> body = await _api.post(
      '/jobs/$jobId/rating',
      body: RatingBody(stars: stars, tags: tags, comment: comment).toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    final Map<String, Object?> rating = body.containsKey('rating')
        ? readMap(body['rating'])
        : body;
    return JobRating.fromJson(rating);
  }

  /// Some endpoints answer `{ job: {...} }`, some answer the job directly.
  Map<String, Object?> _unwrapJob(Map<String, Object?> body) {
    final Object? nested = body['job'];
    if (nested is Map) {
      return readMap(nested);
    }
    return body;
  }

  /// The proof record is read back from the job, not from a separate route.
  JobProof? proofOf(Job job) => job.proof;
}
