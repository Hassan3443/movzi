import 'package:http/http.dart' as http;

import '../api/api_client.dart';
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
