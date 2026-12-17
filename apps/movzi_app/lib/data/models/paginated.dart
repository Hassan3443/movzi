import 'json_utils.dart';

/// One page of a cursor-paginated list. Every list endpoint in API.md returns
/// this shape: items plus the cursor for the next page, null at the end.
class Paginated<T> {
  const Paginated({required this.items, this.nextCursor});

  final List<T> items;
  final String? nextCursor;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  static Paginated<T> fromJson<T>(
    Map<String, Object?> json,
    T Function(Map<String, Object?> item) parse, {
    String itemsKey = 'items',
  }) {
    final List<Map<String, Object?>> raw =
        readMapList(json[itemsKey] ?? json['data'] ?? json['results']);
    return Paginated<T>(
      items: raw.map(parse).toList(growable: false),
      nextCursor: readStringOrNull(json['nextCursor'] ?? json['cursor']),
    );
  }

  /// Some endpoints return a bare array. Accept both shapes so the client is
  /// not broken by a missing envelope.
  ///
  /// [itemsKey] is the name the endpoint actually uses for its list. The jobs
  /// feed answers `{ "jobs": [...], "nextCursor": ... }`, so without it the
  /// envelope matched none of the fallbacks, the list came back empty, and the
  /// driver's feed showed nothing while the API was returning jobs.
  static Paginated<T> fromAny<T>(
    Object? body,
    T Function(Map<String, Object?> item) parse, {
    String? itemsKey,
  }) {
    if (body is List) {
      return Paginated<T>(
        items: body.map<T>((dynamic item) => parse(item as Map<String, Object?>)).toList(growable: false),
        nextCursor: null,
      );
    }
    return fromJson<T>(readMap(body), parse, itemsKey: itemsKey ?? 'items');
  }
}
