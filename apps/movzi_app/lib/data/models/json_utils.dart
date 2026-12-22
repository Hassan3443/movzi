/// Small, total JSON readers. Every model uses these instead of `as` casts,
/// because a single wrong field on one job must not blank the whole screen,
/// and because the API is allowed to send `null` for optional fields.
library;

int readInt(Object? value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.round() ?? fallback;
  }
  return fallback;
}

int? readIntOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

double readDouble(Object? value, {double fallback = 0}) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? fallback;
  }
  return fallback;
}

double? readDoubleOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}

String readString(Object? value, {String fallback = ''}) {
  if (value is String) {
    return value;
  }
  if (value == null) {
    return fallback;
  }
  return value.toString();
}

String? readStringOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value.trim().isEmpty ? null : value;
  }
  return value.toString();
}

bool readBool(Object? value, {bool fallback = false}) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    final String normalized = value.toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }
  if (value is num) {
    return value != 0;
  }
  return fallback;
}

Map<String, Object?> readMap(Object? value) {
  if (value is Map<String, Object?>) {
    return value;
  }
  if (value is Map) {
    return value.map<String, Object?>(
      (Object? key, Object? item) => MapEntry<String, Object?>(key.toString(), item),
    );
  }
  return <String, Object?>{};
}

List<Map<String, Object?>> readMapList(Object? value) {
  if (value is List) {
    return value.map<Map<String, Object?>>(readMap).toList(growable: false);
  }
  return const <Map<String, Object?>>[];
}

/// A count per key, for the status breakdown a report carries. A body without
/// one is empty rather than invented.
Map<String, int> readIntMap(Object? value) {
  if (value is! Map) return const <String, int>{};
  final Map<String, int> out = <String, int>{};
  value.forEach((Object? k, Object? v) {
    if (k is String && v is num) out[k] = v.round();
  });
  return out;
}

List<String> readStringList(Object? value) {
  if (value is List) {
    return value
        .map<String>((Object? item) => item?.toString() ?? '')
        .where((String item) => item.isNotEmpty)
        .toList(growable: false);
  }
  return const <String>[];
}

/// Drops null values so a PATCH body never sends `"field": null` by accident.
Map<String, Object?> withoutNulls(Map<String, Object?> source) {
  return <String, Object?>{
    for (final MapEntry<String, Object?> entry in source.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}

/// Parses an API timestamp. The contract says ISO-8601 UTC; a missing zone
/// designator is read as UTC rather than as device-local time, because the
/// device is in Cairo and would silently shift every time by two or three
/// hours.
DateTime? readDate(Object? value) {
  if (value == null) {
    return null;
  }
  final String raw = value is String ? value : value.toString();
  if (raw.trim().isEmpty) {
    return null;
  }
  final DateTime? parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return null;
  }
  if (parsed.isUtc) {
    return parsed;
  }
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
  );
}

DateTime readDateOr(Object? value, DateTime fallback) => readDate(value) ?? fallback;
