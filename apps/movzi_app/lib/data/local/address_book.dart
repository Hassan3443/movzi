import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// An address the customer chose to keep.
///
/// The audit (page 6) is explicit that saving an address needs a question, so
/// nothing lands here unless the customer answered yes to one: the booking flow
/// asks once, after a move is placed, and this is where the yes is kept. The zone
/// travels with the text because the price comes from the zone - a saved street
/// with no zone would fill the field and leave the quote stuck.
class SavedAddress {
  const SavedAddress({
    required this.text,
    required this.zoneId,
    required this.zoneName,
    this.lastUsed,
  });

  final String text;
  final String zoneId;
  final String zoneName;
  final DateTime? lastUsed;

  Map<String, Object?> toJson() => <String, Object?>{
        'text': text,
        'zoneId': zoneId,
        'zoneName': zoneName,
        'lastUsed': lastUsed?.toUtc().toIso8601String(),
      };

  factory SavedAddress.fromJson(Map<String, Object?> json) => SavedAddress(
        text: '${json['text'] ?? ''}',
        zoneId: '${json['zoneId'] ?? ''}',
        zoneName: '${json['zoneName'] ?? ''}',
        lastUsed: DateTime.tryParse('${json['lastUsed'] ?? ''}')?.toUtc(),
      );

  /// Two addresses are the same place when they name the same street in the same
  /// zone; a saved "21 Nasr City St." should not appear twice because it was
  /// typed with a trailing space the second time.
  bool samePlace(SavedAddress other) =>
      text.trim() == other.text.trim() && zoneId == other.zoneId;
}

/// The customer's kept addresses, in a list short enough to be a row of chips.
class AddressBook {
  static const String _key = 'movzi.addresses.saved';
  static const int limit = 6;

  Future<List<SavedAddress>> list() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <SavedAddress>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <SavedAddress>[];
      }
      return decoded
          .whereType<Map<String, Object?>>()
          .map(SavedAddress.fromJson)
          .where((SavedAddress a) => a.text.trim().isNotEmpty && a.zoneId.isNotEmpty)
          .toList();
    } on FormatException {
      // A half-written list is not worth crashing a booking over: the chips are a
      // shortcut, and a customer with no shortcuts can still type the address.
      return <SavedAddress>[];
    }
  }

  /// Keeps an address the customer said yes to. The most recent six stay; the one
  /// saved again moves to the front instead of appearing twice.
  Future<List<SavedAddress>> save(SavedAddress address) async {
    final List<SavedAddress> current = await list();
    current.removeWhere((SavedAddress a) => a.samePlace(address));
    current.insert(0, SavedAddress(
      text: address.text.trim(),
      zoneId: address.zoneId,
      zoneName: address.zoneName,
      lastUsed: DateTime.now().toUtc(),
    ));
    final List<SavedAddress> kept =
        current.length > limit ? current.sublist(0, limit) : current;
    await _write(kept);
    return kept;
  }

  Future<List<SavedAddress>> forget(SavedAddress address) async {
    final List<SavedAddress> current = await list()
      ..removeWhere((SavedAddress a) => a.samePlace(address));
    await _write(current);
    return current;
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  Future<void> _write(List<SavedAddress> addresses) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(addresses.map((SavedAddress a) => a.toJson()).toList()));
  }
}
