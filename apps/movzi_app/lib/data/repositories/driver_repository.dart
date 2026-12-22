import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../models/driver_areas.dart';
import '../models/driver_profile.dart';
import '../models/json_utils.dart';
import '../models/requests.dart';
import '../models/wallet.dart';

class DriverRepository {
  DriverRepository(this._api);

  final ApiClient _api;

  Future<DriverProfile> profile() async {
    final Map<String, Object?> body = await _api.get('/driver/profile');
    final Object? nested = body['driverProfile'] ?? body['profile'];
    return DriverProfile.fromJson(nested is Map ? readMap(nested) : body);
  }

  /// The areas this driver takes work in, and the supported list beside them.
  Future<DriverAreas> areas() async {
    return DriverAreas.fromJson(await _api.get('/driver/areas'));
  }

  /// Replaces the list. `all: true` means every supported area and ignores the ids.
  Future<DriverAreas> saveAreas({required bool all, List<String> zoneIds = const <String>[]}) async {
    return DriverAreas.fromJson(
      await _api.put('/driver/areas', body: <String, Object?>{
        'all': all,
        'zoneIds': zoneIds,
      }),
    );
  }

  Future<DriverProfile> updateProfile(DriverProfilePatch patch) async {
    final Map<String, Object?> body = await _api.patch(
      '/driver/profile',
      body: patch.toJson(),
    );
    final Object? nested = body['driverProfile'] ?? body['profile'];
    return DriverProfile.fromJson(nested is Map ? readMap(nested) : body);
  }

  /// Five papers plus the vehicle class and plate. The field names are the
  /// ones API.md names, because the server matches on them.
  /// A retake sends only the papers that changed; a null path means the server
  /// keeps the copy it already accepted.
  Future<DriverProfile> submitKyc({
    String? idFrontPath,
    String? idBackPath,
    String? licencePath,
    String? registrationPath,
    String? vehiclePhotoPath,
    required String vehicleCode,
    required String plate,
    String? idempotencyKey,
  }) async {
    final List<http.MultipartFile> files = <http.MultipartFile>[
      if (idFrontPath != null)
        await _api.file('idFront', idFrontPath, filename: 'id-front.jpg'),
      if (idBackPath != null)
        await _api.file('idBack', idBackPath, filename: 'id-back.jpg'),
      if (licencePath != null)
        await _api.file('licence', licencePath, filename: 'licence.jpg'),
      if (registrationPath != null)
        await _api.file('vehicleRegistration', registrationPath,
            filename: 'registration.jpg'),
      if (vehiclePhotoPath != null)
        await _api.file('vehiclePhoto', vehiclePhotoPath, filename: 'vehicle.jpg'),
    ];
    final bool keepsSome = files.length < 5;
    final Map<String, Object?> body = await _api.postMultipart(
      '/driver/kyc',
      fields: <String, String>{
        'vehicleCode': vehicleCode,
        'plate': plate,
        if (keepsSome) 'keepExisting': 'true',
      },
      files: files,
      idempotencyKey: idempotencyKey ?? ApiClient.newIdempotencyKey(),
    );
    final Object? nested = body['driverProfile'] ?? body['profile'];
    return DriverProfile.fromJson(nested is Map ? readMap(nested) : body);
  }

  /// The driver says what they took at the door. The amount is the job's, sent by
  /// the server; the app sends only the status and, for a part payment, the sum.
  /// [key] makes a queued retry the same confirmation rather than a second one.
  Future<void> recordCashCollection({
    required String jobId,
    required String status,
    int? collectedAmount,
    String? note,
    String? key,
  }) async {
    await _api.post('/driver/jobs/$jobId/cash-collection', body: <String, Object?>{
      'status': status,
      if (collectedAmount != null) 'collectedAmount': collectedAmount,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (key != null) 'key': key,
    });
  }

  Future<Wallet> wallet() async {
    final Map<String, Object?> body = await _api.get('/driver/wallet');
    return Wallet.fromJson(body);
  }

  Future<PayoutInfo> payouts() async {
    final Map<String, Object?> body = await _api.get('/driver/payouts');
    return PayoutInfo.fromJson(body);
  }

  Future<PayoutInfo> requestPayout({
    required String channel,
    required String destination,
  }) async {
    final Map<String, Object?> body = await _api.post('/driver/payouts', body: <String, Object?>{
      'channel': channel,
      'destination': destination,
    });
    // The POST answers with the request it made; the screen wants the list.
    await payouts();
    return PayoutInfo.fromJson(<String, Object?>{
      'terms': body['terms'],
      'balance': body['balance'],
      'canRequest': false,
      'requests': <Object?>[body['request']],
    });
  }

  /// The driver says they paid commission back. This is a claim the server
  /// records, not a settlement: the debt clears when ops confirms the money
  /// arrived, so the screen must not show it as paid.
  Future<void> requestRemittance({
    required int amount,
    String? method,
    String? reference,
    String? note,
  }) async {
    await _api.post('/driver/remittance', body: <String, Object?>{
      'amount': amount,
      if (method != null) 'method': method,
      if (reference != null) 'reference': reference,
      if (note != null) 'note': note,
    }, idempotencyKey: ApiClient.newIdempotencyKey());
  }

  Future<Earnings> earnings({DateTime? from, DateTime? to}) async {
    final Map<String, Object?> body = await _api.get(
      '/driver/earnings',
      query: <String, String>{
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
      },
    );
    return Earnings.fromJson(body);
  }

  Future<DriverProfile> setAvailability({
    required bool available,
    required String zoneId,
  }) async {
    final Map<String, Object?> body = await _api.post(
      '/driver/availability',
      body: AvailabilityBody(available: available, zoneId: zoneId).toJson(),
      idempotencyKey: ApiClient.newIdempotencyKey(),
    );
    final Object? nested = body['driverProfile'] ?? body['profile'];
    if (nested is Map) {
      return DriverProfile.fromJson(readMap(nested));
    }
    return DriverProfile.fromJson(body);
  }
}
