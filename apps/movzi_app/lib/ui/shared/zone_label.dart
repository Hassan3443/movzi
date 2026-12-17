import '../../data/models/job.dart';

/// The zone name to print: Arabic when the screen is Arabic and the server sent
/// an Arabic name, the Latin name otherwise.
///
/// The API sends both - `zoneName` and `zoneNameAr` on a job, `name` and
/// `nameAr` on the zone list - so an Arabic screen has no reason to print
/// "Nasr City". Nothing needs a backend change for this.
String zoneLabel({required bool arabic, String? name, String? nameAr, required String fallback}) {
  final String? arabicName = nameAr?.trim();
  if (arabic && arabicName != null && arabicName.isNotEmpty) {
    return arabicName;
  }
  final String? latin = name?.trim();
  return (latin != null && latin.isNotEmpty) ? latin : fallback;
}

extension JobZoneLabels on Job {
  String pickupLabel(bool arabic, String fallback) => zoneLabel(
        arabic: arabic,
        name: pickupZoneName,
        nameAr: pickupZoneNameAr,
        fallback: fallback,
      );

  String dropoffLabel(bool arabic, String fallback) => zoneLabel(
        arabic: arabic,
        name: dropoffZoneName,
        nameAr: dropoffZoneNameAr,
        fallback: fallback,
      );
}
