import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/manual_entry.dart';

/// Persists manual activity entries, one JSON list per day.
///
/// Stored keys:
/// - [_keyPrefix + date]: String (JSON) - Manual entries for a specific date
class ManualEntryRepository {
  static const String _keyPrefix = 'manual_';

  SharedPreferences? _prefs;

  /// Must be called before any load/save operations.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Loads manual entries for [date].
  List<ManualEntry> loadForDate(DateTime date) {
    final jsonStr = _requirePrefs().getString(_keyForDate(date));
    if (jsonStr == null) return [];

    final jsonList = jsonDecode(jsonStr) as List<dynamic>;
    return jsonList
        .map((e) => ManualEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Saves manual entries for [date], removing the key when empty.
  Future<void> saveForDate(DateTime date, List<ManualEntry> entries) async {
    final prefs = _requirePrefs();
    final key = _keyForDate(date);
    if (entries.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(
      key,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  String _keyForDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$_keyPrefix${date.year}-$month-$day';
  }

  SharedPreferences _requirePrefs() {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }
    return prefs;
  }
}
