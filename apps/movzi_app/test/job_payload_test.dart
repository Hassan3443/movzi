import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/models/job.dart';

/// A payload shaped the way GET /jobs/:id answers. The app used to read flat
/// names (total, pickupZoneName, ...) that the API never sends, so every price
/// came out 0 and the zone names were blank.
void main() {
  final Map<String, Object?> apiJob = <String, Object?>{
    'id': 'job_NWZZZ9MDX8',
    'status': 'assigned',
    'quoteId': 'qte_1',
    'paymentMethod': 'online',
    'receiver': <String, Object?>{'name': 'Nour Adel', 'phone': '+201000000099'},
    'notes': 'Gate code 4417',
    'pickup': <String, Object?>{
      'zoneId': 'zn_nasr_city',
      'zoneName': 'Nasr City',
      'zoneNameAr': 'مدينة نصر',
      'city': 'Cairo',
      'lat': 30.06,
      'lng': 31.34,
      'address': '12 Abbas El Akkad, Nasr City',
    },
    'dropoff': <String, Object?>{
      'zoneId': 'zn_heliopolis',
      'zoneName': 'Heliopolis',
      'zoneNameAr': 'مصر الجديدة',
      'city': 'Cairo',
      'lat': 30.09,
      'lng': 31.32,
      'address': '5 Baghdad St, Heliopolis',
    },
    'scheduledAt': '2026-12-18T09:00:00.000Z',
    'distanceKm': 7.0,
    'vehicle': <String, Object?>{'code': 'V1'},
    'pricing': <String, Object?>{
      'lineItems': <Object?>[],
      'subtotal': 250,
      'total': 250,
      'commission': 38,
      'driverPayout': 212,
      'adjustments': 0,
    },
    'podOtp': '4417',
    'biddable': false,
    'createdAt': '2026-12-17T00:00:00.000Z',
    'driver': <String, Object?>{'id': 'usr_drv_mahmoud', 'name': 'Mahmoud Abdel-Rahman'},
  };

  group('the job payload', () {
    test('reads the price from pricing, not from a flat total', () {
      final Job job = Job.fromJson(apiJob);
      expect(job.total, 250);
      expect(job.commission, 38);
      expect(job.driverPayout, 212);
    });

    test('reads both zones, in both scripts, with their addresses', () {
      final Job job = Job.fromJson(apiJob);
      expect(job.pickupZoneId, 'zn_nasr_city');
      expect(job.pickupZoneName, 'Nasr City');
      expect(job.pickupZoneNameAr, 'مدينة نصر');
      expect(job.pickupAddress, '12 Abbas El Akkad, Nasr City');
      expect(job.dropoffZoneName, 'Heliopolis');
      expect(job.dropoffZoneNameAr, 'مصر الجديدة');
      expect(job.dropoffAddress, '5 Baghdad St, Heliopolis');
      expect(job.distanceKm, 7.0);
      expect(job.vehicleCode, 'V1');
    });

    test('reads the receiver, the code and the driver', () {
      final Job job = Job.fromJson(apiJob);
      expect(job.receiverName, 'Nour Adel');
      expect(job.receiverPhone, '+201000000099');
      expect(job.otpCode, '4417');
      expect(job.driverName, 'Mahmoud Abdel-Rahman');
    });

    test('an open offer with a hidden receiver parses to nulls, not a crash', () {
      final Map<String, Object?> offer = Map<String, Object?>.from(apiJob)
        ..['receiver'] = <String, Object?>{'name': null, 'phone': null}
        ..['notes'] = null
        ..remove('podOtp');
      final Job job = Job.fromJson(offer);
      expect(job.receiverName, isNull);
      expect(job.receiverPhone, isNull);
      expect(job.notes, isNull);
      expect(job.otpCode, isNull);
    });

    test('still reads the flat shape the offline queue writes', () {
      final Job original = Job.fromJson(apiJob);
      final Job roundTripped = Job.fromJson(original.toJson());
      expect(roundTripped.total, original.total);
      expect(roundTripped.pickupZoneName, original.pickupZoneName);
      expect(roundTripped.pickupZoneNameAr, original.pickupZoneNameAr);
      expect(roundTripped.dropoffAddress, original.dropoffAddress);
      expect(roundTripped.distanceKm, original.distanceKm);
      expect(roundTripped.vehicleCode, original.vehicleCode);
    });
  });
}
