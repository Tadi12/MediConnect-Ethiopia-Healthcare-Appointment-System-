import 'package:shared_preferences/shared_preferences.dart';

/// A login identifier the person asked MediConnect to remember.
class RememberedLogin {
  const RememberedLogin({required this.identifier});

  final String identifier;
}

/// Persistence boundary for the login screen's "Remember me" option.
///
/// Only the identifier is stored — never the password or any token.
abstract class LoginPreferences {
  Future<RememberedLogin?> load();
  Future<void> save(RememberedLogin login);
  Future<void> clear();
}

class SharedPreferencesLoginPreferences implements LoginPreferences {
  static const _identifierKey = 'mediconnect.login.rememberedIdentifier';
  static const _rememberKey = 'mediconnect.login.rememberMe';

  @override
  Future<RememberedLogin?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_rememberKey) ?? false)) return null;
      final identifier = prefs.getString(_identifierKey)?.trim();
      if (identifier == null || identifier.isEmpty) return null;
      return RememberedLogin(identifier: identifier);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(RememberedLogin login) async {
    final identifier = login.identifier.trim();
    if (identifier.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_rememberKey, true);
      await prefs.setString(_identifierKey, identifier);
    } catch (_) {
      // Remembering is best-effort; sign-in still works without persistence.
    }
  }

  @override
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_rememberKey, false);
      await prefs.remove(_identifierKey);
    } catch (_) {
      // Nothing stored on this platform.
    }
  }
}
