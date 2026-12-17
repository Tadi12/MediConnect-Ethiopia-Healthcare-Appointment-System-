import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';

/// Stores accessibility and locale preferences on the device using
/// `shared_preferences`.
///
/// Missing plugin implementations and storage errors are tolerated: settings
/// simply fall back to in-memory defaults for the session.
class SharedPreferencesAppSettingsStorage implements AppSettingsStorage {
  static const _prefix = 'mediconnect.settings.';
  static const _language = '${_prefix}language';
  static const _calendar = '${_prefix}calendar';
  static const _themeMode = '${_prefix}themeMode';
  static const _textScale = '${_prefix}textScale';
  static const _contrastMode = '${_prefix}contrastMode';
  static const _largeTouchTargets = '${_prefix}largeTouchTargets';
  static const _reduceAnimations = '${_prefix}reduceAnimations';
  static const _hapticFeedback = '${_prefix}hapticFeedback';
  static const _voiceAssistance = '${_prefix}voiceAssistance';
  static const _spokenNotifications = '${_prefix}spokenNotifications';
  static const _voiceSearch = '${_prefix}voiceSearch';
  static const _voiceNavigation = '${_prefix}voiceNavigation';
  static const _voiceLanguage = '${_prefix}voiceLanguage';

  @override
  Future<AppSettingsState?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasSettings = prefs.getKeys().any((key) => key.startsWith(_prefix));
      if (!hasSettings) return null;

      return AppSettingsState(
        language: _languageFrom(prefs.getString(_language)),
        calendar: _calendarFrom(prefs.getString(_calendar)),
        themeMode: _themeModeFrom(prefs.getString(_themeMode)),
        textScale: prefs.getDouble(_textScale) ?? 1.0,
        contrastMode: _contrastFrom(prefs.getString(_contrastMode)),
        largeTouchTargets: prefs.getBool(_largeTouchTargets) ?? false,
        reduceAnimations: prefs.getBool(_reduceAnimations) ?? false,
        hapticFeedback: prefs.getBool(_hapticFeedback) ?? false,
        voiceAssistance: prefs.getBool(_voiceAssistance) ?? false,
        spokenNotifications: prefs.getBool(_spokenNotifications) ?? false,
        voiceSearch: prefs.getBool(_voiceSearch) ?? true,
        voiceNavigation: prefs.getBool(_voiceNavigation) ?? true,
        voiceLanguage: _languageFrom(prefs.getString(_voiceLanguage)),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(AppSettingsState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_language, state.language.name);
      await prefs.setString(_calendar, state.calendar.name);
      await prefs.setString(_themeMode, state.themeMode.name);
      await prefs.setDouble(_textScale, state.textScale);
      await prefs.setString(_contrastMode, state.contrastMode.name);
      await prefs.setBool(_largeTouchTargets, state.largeTouchTargets);
      await prefs.setBool(_reduceAnimations, state.reduceAnimations);
      await prefs.setBool(_hapticFeedback, state.hapticFeedback);
      await prefs.setBool(_voiceAssistance, state.voiceAssistance);
      await prefs.setBool(_spokenNotifications, state.spokenNotifications);
      await prefs.setBool(_voiceSearch, state.voiceSearch);
      await prefs.setBool(_voiceNavigation, state.voiceNavigation);
      await prefs.setString(_voiceLanguage, state.voiceLanguage.name);
    } catch (_) {
      // Persistence is best-effort; the in-memory state stays authoritative.
    }
  }

  AppLanguage _languageFrom(String? raw) =>
      raw == AppLanguage.am.name ? AppLanguage.am : AppLanguage.en;

  CalendarPreference _calendarFrom(String? raw) =>
      raw == CalendarPreference.ec.name
      ? CalendarPreference.ec
      : CalendarPreference.gc;

  ThemeMode _themeModeFrom(String? raw) => switch (raw) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  ContrastMode _contrastFrom(String? raw) => switch (raw) {
    'highContrastLight' => ContrastMode.highContrastLight,
    'highContrastDark' => ContrastMode.highContrastDark,
    _ => ContrastMode.standard,
  };
}
