import 'package:shared_preferences/shared_preferences.dart';

/// The two driver choices that belong to the phone, not to the account.
///
/// Which maps app opens for a turn and which sound a job alert makes are
/// device habits: a driver who switched to Waze on their own phone does not
/// want that choice following them onto a borrowed one. Both live here, so
/// they work with no signal and cost the server nothing.
class DriverPrefs {
  static const String _navKey = 'movzi.driver.navApp';
  static const String _soundKey = 'movzi.driver.notificationSound';

  static const String navSystem = 'system';
  static const List<String> navApps = <String>['system', 'google', 'waze', 'apple'];

  static const String soundDefault = 'default';
  static const List<String> sounds = <String>['default', 'bell', 'short', 'silent'];

  Future<String> navApp() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? value = prefs.getString(_navKey);
    return navApps.contains(value) ? value! : navSystem;
  }

  Future<void> setNavApp(String value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_navKey, navApps.contains(value) ? value : navSystem);
  }

  Future<String> notificationSound() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? value = prefs.getString(_soundKey);
    return sounds.contains(value) ? value! : soundDefault;
  }

  Future<void> setNotificationSound(String value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_soundKey, sounds.contains(value) ? value : soundDefault);
  }
}

/// One loaded pair, so a screen shows the saved choice instead of a default
/// that flips under the driver's thumb while the read is in flight.
class DriverPrefsValue {
  const DriverPrefsValue({this.navApp = DriverPrefs.navSystem, this.sound = DriverPrefs.soundDefault});

  final String navApp;
  final String sound;

  DriverPrefsValue copyWith({String? navApp, String? sound}) =>
      DriverPrefsValue(navApp: navApp ?? this.navApp, sound: sound ?? this.sound);
}
