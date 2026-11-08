import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which UI language the player sees. English is the default (docs/i18n.md);
/// the player's choice persists across restarts via shared_preferences.
class LocaleController extends ValueNotifier<Locale> {
  LocaleController(super.initial);

  static const _prefsKey = 'kap_locale';

  /// Reads the saved choice (if any) and returns a ready controller. English
  /// is the default when nothing is saved or the saved value is unknown.
  static Future<LocaleController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    return LocaleController(saved == 'nb' ? const Locale('nb') : const Locale('en'));
  }

  Future<void> setLocale(Locale locale) async {
    if (value == locale) return;
    value = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, locale.languageCode);
  }
}
