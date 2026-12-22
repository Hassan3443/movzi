import 'job.dart';
import 'json_utils.dart';

/// Every request body the client sends. They are typed so a screen cannot
/// send a field the API does not accept, and so a repository test can assert
/// the exact JSON.

class OtpRequestBody {
  const OtpRequestBody({required this.phone});

  final String phone;

  Map<String, Object?> toJson() => <String, Object?>{'phone': phone};
}

class OtpVerifyBody {
  const OtpVerifyBody({
    required this.requestId,
    required this.code,
    required this.role,
    this.name,
  });

  final String requestId;
  final String code;
  final String role;
  final String? name;

  Map<String, Object?> toJson() => <String, Object?>{
        'requestId': requestId,
        'code': code,
        'role': role,
        if (name != null && name!.trim().isNotEmpty) 'name': name!.trim(),
      };
}

class QuoteItemBody {
  const QuoteItemBody({
    required this.category,
    required this.quantity,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.weightKg,
  });

  /// One of `furniture`, `appliance`, `cartons`, `stock`, `other`.
  final String category;
  final int quantity;
  final double? lengthCm;
  final double? widthCm;
  final double? heightCm;
  final double? weightKg;

  Map<String, Object?> toJson() => <String, Object?>{
        'category': category,
        'quantity': quantity,
        if (lengthCm != null) 'lengthCm': lengthCm,
        if (widthCm != null) 'widthCm': widthCm,
        if (heightCm != null) 'heightCm': heightCm,
        if (weightKg != null) 'weightKg': weightKg,
      };

  Map<String, Object?> toJsonCompact() => withoutNulls(toJson());
}

class QuoteRequestBody {
  const QuoteRequestBody({
    required this.pickupZoneId,
    required this.dropoffZoneId,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.scheduledAt,
    required this.items,
    required this.needsLoadingHelp,
    required this.stairsFloors,
    required this.photoIds,
    this.weightKg,
    this.volumeM3,
  });

  final String pickupZoneId;
  final String dropoffZoneId;
  final String pickupAddress;
  final String dropoffAddress;
  final DateTime scheduledAt;
  final List<QuoteItemBody> items;
  final bool needsLoadingHelp;
  final int stairsFloors;
  final List<String> photoIds;

  /// What the person said the load weighs and measures. Null means the estimate
  /// stands; anything here replaces it, and the price follows.
  final double? weightKg;
  final double? volumeM3;

  Map<String, Object?> toJson() => <String, Object?>{
        'pickupZoneId': pickupZoneId,
        'dropoffZoneId': dropoffZoneId,
        'pickupAddress': pickupAddress,
        'dropoffAddress': dropoffAddress,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        'items': items.map((QuoteItemBody e) => e.toJson()).toList(),
        'needsLoadingHelp': needsLoadingHelp,
        'stairsFloors': stairsFloors,
        'photoIds': photoIds,
        if (weightKg != null) 'weightKg': weightKg,
        if (volumeM3 != null) 'volumeM3': volumeM3,
      };
}

class CreateJobBody {
  const CreateJobBody({
    required this.quoteId,
    required this.paymentMethod,
    required this.receiverName,
    required this.receiverPhone,
    this.notes,
  });

  final String quoteId;

  /// `cod` or `online`.
  final String paymentMethod;
  final String receiverName;
  final String receiverPhone;
  final String? notes;

  Map<String, Object?> toJson() => <String, Object?>{
        'quoteId': quoteId,
        'paymentMethod': paymentMethod,
        'receiverName': receiverName,
        'receiverPhone': receiverPhone,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
      };
}

class AdvanceBody {
  const AdvanceBody(this.to);

  final JobStatus to;

  Map<String, Object?> toJson() => <String, Object?>{'to': jobStatusToWire(to)};
}

class LocationPingBody {
  const LocationPingBody({required this.lat, required this.lng, required this.at});

  final double lat;
  final double lng;
  final DateTime at;

  Map<String, Object?> toJson() => <String, Object?>{
        'lat': lat,
        'lng': lng,
        'at': at.toUtc().toIso8601String(),
      };
}

class BidBody {
  const BidBody({required this.amount});

  final int amount;

  Map<String, Object?> toJson() => <String, Object?>{'amount': amount};
}

class CancelBody {
  const CancelBody({required this.reason});

  final String reason;

  Map<String, Object?> toJson() => <String, Object?>{'reason': reason};
}

class PodOtpBody {
  const PodOtpBody({required this.code});

  final String code;

  Map<String, Object?> toJson() => <String, Object?>{'code': code};
}

class RatingBody {
  const RatingBody({required this.stars, required this.tags, this.comment});

  final int stars;
  final List<String> tags;
  final String? comment;

  Map<String, Object?> toJson() => <String, Object?>{
        'stars': stars,
        'tags': tags,
        if (comment != null && comment!.trim().isNotEmpty) 'comment': comment!.trim(),
      };
}

class DriverProfilePatch {
  const DriverProfilePatch({this.vehicleCode, this.plate, this.photoUrl});

  final String? vehicleCode;
  final String? plate;
  final String? photoUrl;

  Map<String, Object?> toJson() => withoutNulls(<String, Object?>{
        'vehicleCode': vehicleCode,
        'plate': plate,
        'photoUrl': photoUrl,
      });
}

class AvailabilityBody {
  const AvailabilityBody({required this.available, required this.zoneId});

  final bool available;
  final String zoneId;

  Map<String, Object?> toJson() => <String, Object?>{
        'available': available,
        'zoneId': zoneId,
      };
}

/// The OTP request response, which carries `devCode` only on a dev backend.
class OtpRequestResult {
  const OtpRequestResult({
    required this.requestId,
    required this.expiresAt,
    this.devCode,
    this.codeLength = 0,
    this.delivery = 'none',
  });

  final String requestId;
  final DateTime expiresAt;
  final String? devCode;

  /// What the server did with the code: 'sms' when it handed a message to a
  /// gateway, 'none' when it did not. The screen says "we sent you a code" only on
  /// 'sms' - the audit found the app saying it with nothing behind it (page 13).
  final String delivery;

  bool get sent => delivery == 'sms';

  /// How many digits this server issues, or 0 when it did not say. It travels
  /// with the request so the field and the guard follow the server instead of a
  /// constant that can drift from it: a six-digit client against a four-digit
  /// server refuses every code before it is even sent.
  final int codeLength;

  factory OtpRequestResult.fromJson(Map<String, Object?> json) {
    final Object? raw = json['codeLength'];
    final int length = raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}') ?? 0;
    return OtpRequestResult(
      requestId: readString(json['requestId']),
      expiresAt: readDateOr(json['expiresAt'], DateTime.now().toUtc().add(const Duration(minutes: 5))),
      delivery: (json['delivery'] as String?) ?? 'none',
      devCode: readStringOrNull(json['devCode']),
      // 0 means this server did not say. The screen then accepts any sane
      // length instead of guessing a number and refusing a valid code.
      codeLength: length == 0 ? 0 : length.clamp(4, 8),
    );
  }
}
