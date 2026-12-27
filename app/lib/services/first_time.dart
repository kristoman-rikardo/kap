import 'package:shared_preferences/shared_preferences.dart';

/// What this player has already been told once. Until [load] has run (tests)
/// everything counts as told, so nothing pops up uninvited.
abstract final class FirstTime {
  static SharedPreferences? _prefs;

  static Future<void> load() async => _prefs = await SharedPreferences.getInstance();

  static bool _told(String key) => _prefs == null || (_prefs!.getBool(key) ?? false);

  static bool get letterRead => _told('moat_letter');
  static void letterDone() => _prefs?.setBool('moat_letter', true);

  static bool get knowsPoints => _told('moat_points');
  static void pointsLearned() => _prefs?.setBool('moat_points', true);

  static bool get knowsNumbers => _told('moat_numbers');
  static void numbersLearned() => _prefs?.setBool('moat_numbers', true);
}
