import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/data/models/job.dart';
import 'package:movzi_app/data/models/paginated.dart';

/// The feed's envelope. The server answers `{ "jobs": [...], "nextCursor": null }`, and
/// the client looked for `items`, `data` or `results`, found none of them, and showed an
/// empty driver feed while the API was returning jobs.
void main() {
  group('the jobs feed envelope', () {
    final Map<String, Object?> job = <String, Object?>{
      'id': 'job_1',
      'status': 'requested',
      'createdAt': '2026-12-17T00:00:00.000Z',
      'scheduledAt': '2026-12-18T09:00:00.000Z',
      'pickupZoneId': 'zn_nasr_city',
      'pickupZoneName': 'Nasr City',
      'dropoffZoneId': 'zn_maali',
      'dropoffZoneName': 'Maadi',
      'distanceKm': 7.0,
      'vehicleCode': 'V1',
      'total': 250,
      'paymentMethod': 'cod',
      'biddable': false,
    };

    test('reads the jobs key the API actually sends', () {
      final Paginated<Job> page = Paginated.fromAny<Job>(
        <String, Object?>{'jobs': <Object?>[job], 'nextCursor': null},
        Job.fromJson,
        itemsKey: 'jobs',
      );
      expect(page.items, hasLength(1));
      expect(page.items.single.id, 'job_1');
      expect(page.nextCursor, isNull);
    });

    test('still reads an items envelope and a bare array', () {
      final Paginated<Job> byItems = Paginated.fromAny<Job>(
        <String, Object?>{'items': <Object?>[job]},
        Job.fromJson,
      );
      expect(byItems.items, hasLength(1));
      final Paginated<Job> bare = Paginated.fromAny<Job>(<Object?>[job], Job.fromJson);
      expect(bare.items, hasLength(1));
    });

    test('an empty jobs list is empty, not an error', () {
      final Paginated<Job> page = Paginated.fromAny<Job>(
        <String, Object?>{'jobs': <Object?>[], 'nextCursor': null},
        Job.fromJson,
        itemsKey: 'jobs',
      );
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });
  });
}
