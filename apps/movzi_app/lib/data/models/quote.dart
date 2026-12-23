import '../../core/formatting/cairo_date.dart';
import '../../core/config/vehicle_classes.dart';
import 'json_utils.dart';

/// One priced line in the breakdown. The API sends its own labels; the app
/// prefers a localised label by [kind] and falls back to the API's text.
class QuoteLineItem {
  const QuoteLineItem({
    required this.label,
    required this.amount,
    this.kind,
    this.labelAr,
  });

  final String label;
  final int amount;

  /// The server's own Arabic label for this line. The API sends the line already
  /// worded for the reader ("أجرة أساسية — ربع نقل (V1)"), and until this was
  /// read the client printed three separate charges under one label, «رسوم أخرى».
  final String? labelAr;

  /// `base`, `distance`, `loading`, `stairs`, `waiting`, `return`, or null
  /// when the server adds a line this client does not know yet.
  final String? kind;

  factory QuoteLineItem.fromJson(Map<String, Object?> json) {
    return QuoteLineItem(
      label: readString(json['label']),
      labelAr: readStringOrNull(json['labelAr']),
      amount: readInt(json['amount']),
      kind: readStringOrNull(json['kind'] ?? json['code']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'label': label,
        if (labelAr != null) 'labelAr': labelAr,
        'amount': amount,
        if (kind != null) 'kind': kind,
      };
}

/// A different vehicle class at its own total, offered after the estimate.
class QuoteAlternative {
  const QuoteAlternative({required this.vehicleCode, required this.total});

  final String vehicleCode;
  final int total;

  factory QuoteAlternative.fromJson(Map<String, Object?> json) {
    return QuoteAlternative(
      vehicleCode: readString(json['vehicleCode'] ?? json['code']).toUpperCase(),
      total: readInt(json['total']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'vehicleCode': vehicleCode,
        'total': total,
      };
}

class ReturnLegOffer {
  const ReturnLegOffer({required this.available, this.priceFrom, this.note});

  final bool available;
  final int? priceFrom;
  final String? note;

  static const ReturnLegOffer none = ReturnLegOffer(available: false);

  factory ReturnLegOffer.fromJson(Map<String, Object?> json) {
    return ReturnLegOffer(
      available: readBool(json['available']),
      priceFrom: readIntOrNull(json['priceFrom']),
      note: readStringOrNull(json['note']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'available': available,
        'priceFrom': priceFrom,
        'note': note,
      };
}

/// The estimator's answer: which class fits, and in the estimator's words why.
class VehicleChoice {
  const VehicleChoice({required this.code, required this.name, required this.reason});

  final String code;
  final String name;
  final String reason;

  VehicleClassInfo? get info => VehicleCatalog.byCode(code);

  factory VehicleChoice.fromJson(Map<String, Object?> json) {
    return VehicleChoice(
      code: readString(json['code']).toUpperCase(),
      name: readString(json['name']),
      reason: readString(json['reason']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code,
        'name': name,
        'reason': reason,
      };
}

class Quote {
  const Quote({
    required this.quoteId,
    required this.expiresAt,
    required this.distanceKm,
    required this.vehicle,
    required this.lineItems,
    required this.subtotal,
    required this.total,
    required this.commission,
    required this.driverPayout,
    required this.alternatives,
    required this.returnLeg,
    this.overflow = false,
    this.volumeM3 = 0,
    this.weightKg = 0,
  });

  final String quoteId;
  final DateTime expiresAt;
  final double distanceKm;
  final VehicleChoice vehicle;
  final List<QuoteLineItem> lineItems;
  final int subtotal;
  final int total;
  final int commission;
  final int driverPayout;
  final List<QuoteAlternative> alternatives;
  final ReturnLegOffer returnLeg;

  /// What the load measures, from the estimator. Zero when an older payload did not carry
  /// it, in which case the price screen draws no load bar rather than an empty one.
  final bool overflow;
  final double volumeM3;
  final double weightKg;

  bool get isExpired => CairoDate.now.toUtc().isAfter(expiresAt.toUtc());

  /// The alternative for a given class, if the server offered one. The chosen
  /// class itself is not in [alternatives]; it is [total].
  int totalFor(String vehicleCode) {
    if (vehicleCode == vehicle.code) {
      return total;
    }
    for (final QuoteAlternative alternative in alternatives) {
      if (alternative.vehicleCode == vehicleCode) {
        return alternative.total;
      }
    }
    return total;
  }

  factory Quote.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> vehicleJson = readMap(json['vehicle']);
    final DateTime? expires = readDate(json['expiresAt']);
    return Quote(
      quoteId: readString(json['quoteId'] ?? json['id']),
      expiresAt: expires ?? CairoDate.now.toUtc().add(const Duration(minutes: 15)),
      distanceKm: readDouble(json['distanceKm']),
      vehicle: VehicleChoice.fromJson(vehicleJson),
      lineItems: readMapList(json['lineItems'])
          .map(QuoteLineItem.fromJson)
          .toList(growable: false),
      subtotal: readInt(json['subtotal']),
      total: readInt(json['total']),
      commission: readInt(json['commission']),
      driverPayout: readInt(json['driverPayout']),
      alternatives: readMapList(json['alternatives'])
          .map(QuoteAlternative.fromJson)
          .toList(growable: false),
      overflow: readMap(json['estimate'])['overflow'] == true,
      volumeM3: readDouble(readMap(json['estimate'])['volumeM3']),
      weightKg: readDouble(readMap(json['estimate'])['weightKg']),
      returnLeg: json['returnLeg'] == null
          ? ReturnLegOffer.none
          : ReturnLegOffer.fromJson(readMap(json['returnLeg'])),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'quoteId': quoteId,
        'estimate': <String, Object?>{'volumeM3': volumeM3, 'weightKg': weightKg, 'overflow': overflow},
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'distanceKm': distanceKm,
        'vehicle': vehicle.toJson(),
        'lineItems': lineItems.map((QuoteLineItem e) => e.toJson()).toList(),
        'subtotal': subtotal,
        'total': total,
        'commission': commission,
        'driverPayout': driverPayout,
        'alternatives': alternatives.map((QuoteAlternative e) => e.toJson()).toList(),
        'returnLeg': returnLeg.toJson(),
      };
}

/// What `POST /quotes/:id/photos` returns for one uploaded load photo.
class UploadedPhoto {
  const UploadedPhoto({
    required this.photoId,
    required this.url,
    this.width,
    this.height,
  });

  final String photoId;
  final String url;
  final int? width;
  final int? height;

  factory UploadedPhoto.fromJson(Map<String, Object?> json) {
    return UploadedPhoto(
      photoId: readString(json['photoId'] ?? json['id']),
      url: readString(json['url']),
      width: readIntOrNull(json['width']),
      height: readIntOrNull(json['height']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'photoId': photoId,
        'url': url,
        'width': width,
        'height': height,
      };
}
