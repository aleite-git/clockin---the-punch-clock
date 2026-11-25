import 'package:shared_preferences/shared_preferences.dart';

/// Persists pomodoro timer settings.
///
/// Stored keys:
/// - [_keyMinutes]: int - Configured session length in minutes
class PomodoroSettingsRepository {
  static const String _keyMinutes = 'pomodoroMinutes';

  SharedPreferences? _prefs;

  /// Must be called before any load/save operations.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Returns the saved session length, or null if none was saved.
  int? loadMinutes() => _requirePrefs().getInt(_keyMinutes);

  /// Saves the session length.
  Future<void> saveMinutes(int minutes) async {
    await _requirePrefs().setInt(_keyMinutes, minutes);
  }

  SharedPreferences _requirePrefs() {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }
    return prefs;
  }
}
