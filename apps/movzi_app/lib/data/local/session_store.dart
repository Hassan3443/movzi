import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists the bearer token and the last known user so a driver reopening
/// the app in a dead zone lands on their job, not on the sign-in screen.
class SessionStore {
  static const String _tokenKey = 'movzi.session.token';
  static const String _userKey = 'movzi.session.user';
  static const String _localeKey = 'movzi.settings.locale';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<StoredSession?> load() async {
    final SharedPreferences prefs = await _prefs;
    final String? token = prefs.getString(_tokenKey);
    if (token == null || token.isEmpty) {
      return null;
    }
    final String? rawUser = prefs.getString(_userKey);
    Map<String, Object?>? user;
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          user = decoded.map<String, Object?>(
            (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
          );
        }
      } on FormatException {
        user = null;
      }
    }
    return StoredSession(token: token, user: user);
  }

  Future<void> save({required String token, required Map<String, Object?> user}) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_userKey, jsonEncode(user));
  }

  Future<void> saveUser(Map<String, Object?> user) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_userKey, jsonEncode(user));
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await _prefs;
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  /// `ar` or `en`. Absent means "follow the device", which the app treats as
  /// Arabic because Arabic is the default locale.
  Future<String?> loadLocale() async {
    final SharedPreferences prefs = await _prefs;
    return prefs.getString(_localeKey);
  }

  Future<void> saveLocale(String languageCode) async {
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_localeKey, languageCode);
  }
}

class StoredSession {
  const StoredSession({required this.token, this.user});

  final String token;
  final Map<String, Object?>? user;
}
