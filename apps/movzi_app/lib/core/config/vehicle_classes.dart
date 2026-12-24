/// Mirrors the server catalogue in ascending capacity order.
class VehicleClassInfo {
  const VehicleClassInfo({
    required this.code,
    required this.arabicName,
    required this.englishName,
    required this.payloadKg,
    required this.volumeM3,
    required this.baseFare,
    required this.perKm,
    required this.minimumFare,
    required this.arabicDescription,
    required this.englishDescription,
  });

  /// Stable wire code, independent of catalogue position.
  final String code;

  /// Market name shown in Arabic.
  final String arabicName;

  /// Market name shown in English.
  final String englishName;

  final int payloadKg;
  final double volumeM3;

  /// Base price in whole EGP.
  final int baseFare;

  /// EGP per km, kept as a double because the tariff is 9.5.
  final double perKm;

  final int minimumFare;

  final String arabicDescription;
  final String englishDescription;

  String name({required bool arabic}) => arabic ? arabicName : englishName;
  String description({required bool arabic}) =>
      arabic ? arabicDescription : englishDescription;
}

abstract final class VehicleCatalog {
  static const VehicleClassInfo tricycle = VehicleClassInfo(
    code: 'V0',
    arabicName: 'تروسيكل',
    englishName: 'Cargo tricycle',
    payloadKg: 200,
    volumeM3: 0.75,
    baseFare: 65,
    perKm: 6,
    minimumFare: 130,
    arabicDescription: 'كراتين وطلبات صغيرة',
    englishDescription: 'Small boxes and parcels',
  );

  static const VehicleClassInfo light = VehicleClassInfo(
    code: 'V1',
    arabicName: 'ربع نقل',
    englishName: 'Light',
    payloadKg: 750,
    volumeM3: 3,
    baseFare: 120,
    perKm: 9.5,
    minimumFare: 250,
    arabicDescription: 'تلاجة، غسالة، كنبة، كراتين شقة صغيرة',
    englishDescription: 'Fridge, washer, sofa, a few boxes',
  );

  static const VehicleClassInfo dabbaba = VehicleClassInfo(
    code: 'V4',
    arabicName: 'دبابة',
    englishName: 'Dabbaba pickup',
    payloadKg: 1000,
    volumeM3: 4,
    baseFare: 150,
    perKm: 11,
    minimumFare: 300,
    arabicDescription: 'بضاعة محلات وحمولات متوسطة',
    englishDescription: 'Shop supplies and mid-size loads',
  );

  static const VehicleClassInfo medium = VehicleClassInfo(
    code: 'V2',
    arabicName: 'نص نقل',
    englishName: 'Medium',
    payloadKg: 1200,
    volumeM3: 9,
    baseFare: 180,
    perKm: 12,
    minimumFare: 350,
    arabicDescription: 'بضاعة محل، أجهزة متعددة، نقل أوضتين',
    englishDescription: 'Shop stock, several appliances, two rooms',
  );

  static const VehicleClassInfo jumbo = VehicleClassInfo(
    code: 'V3',
    arabicName: 'جامبو',
    englishName: 'Jumbo',
    payloadKg: 2500,
    volumeM3: 18,
    baseFare: 280,
    perKm: 16,
    minimumFare: 550,
    arabicDescription: 'أكبر حمولة خفيفة: مخزون كامل أو عفش كبير',
    englishDescription: 'The largest light load: full stock or big furniture',
  );

  static const List<VehicleClassInfo> all = <VehicleClassInfo>[tricycle, light, dabbaba, medium, jumbo];

  /// The old body-style names the API and the demo fixtures still carry. A
  /// reviewer reading «van» in an Arabic queue is reading an internal code, and
  /// the class it means is not a guess: these aliases keep their original meaning.
  static const Map<String, String> _legacy = <String, String>{
    'TRICYCLE': 'V0',
    'DABBABA': 'V4',
    'PICKUP': 'V1',
    'LIGHT': 'V1',
    'VAN': 'V2',
    'MEDIUM': 'V2',
    'BOX': 'V3',
    'JUMBO': 'V3',
  };

  static VehicleClassInfo? byCode(String? code) {
    if (code == null) {
      return null;
    }
    final String normalized = code.trim().toUpperCase();
    final String wanted = _legacy[normalized] ?? normalized;
    for (final VehicleClassInfo item in all) {
      if (item.code == wanted) {
        return item;
      }
    }
    return null;
  }

  static VehicleClassInfo byCodeOrThrow(String code) {
    final VehicleClassInfo? found = byCode(code);
    if (found == null) {
      throw ArgumentError.value(code, 'code', 'Unknown vehicle class');
    }
    return found;
  }
}
