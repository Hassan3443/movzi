import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/zone.dart';
import 'providers.dart';

/// The 14 seeded service areas. Loaded once and kept: the picker is opened
/// many times in one request flow and the list does not change per session.
final FutureProvider<List<Zone>> zonesProvider = FutureProvider<List<Zone>>((Ref ref) async {
  return ref.watch(quoteRepositoryProvider).zones();
});

/// Zones filtered by a search string, matching the area name or the city.
/// Arabic and English spellings both come from the server, so no
/// transliteration table is needed here.
List<Zone> filterZones(List<Zone> zones, String query) {
  final String needle = query.trim().toLowerCase();
  if (needle.isEmpty) {
    return zones;
  }
  return zones
      .where((Zone zone) =>
          zone.name.toLowerCase().contains(needle) ||
          (zone.nameAr?.toLowerCase().contains(needle) ?? false) ||
          zone.city.toLowerCase().contains(needle))
      .toList(growable: false);
}
