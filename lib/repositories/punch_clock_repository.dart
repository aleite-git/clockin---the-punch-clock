import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/punch_clock_state.dart';
import '../models/time_entry.dart';

/// Repository layer that encapsulates all persistence operations.
///
/// This abstraction keeps the UI and controller layers decoupled from
/// the specific storage mechanism (shared_preferences). If we later
/// want to switch to SQLite, Hive, or another storage solution,
/// only this file needs to change.
///
/// Stored keys:
/// - [_keyPunchedIn]: bool - Whether currently punched in
/// - [_keyStartTimestampEpochMs]: int? - Epoch milliseconds when punched in
/// - [_keyLastElapsedMs]: int - Last known elapsed time in milliseconds
/// - [_keyCurrentNote]: String? - Description typed for the running session
/// - [_keyEntriesPrefix + date]: String (JSON) - Time entries for a specific date
class PunchClockRepository {
  static const String _keyPunchedIn = 'punchedIn';
  static const String _keyStartTimestampEpochMs = 'startTimestampEpochMs';
  static const String _keyLastElapsedMs = 'lastElapsedMs';
  static const String _keyEntriesPrefix = 'entries_';
  static const String _keyCurrentNote = 'currentNote';

  SharedPreferences? _prefs;

  /// Initializes the repository by obtaining a SharedPreferences instance.
  /// Must be called before any load/save operations.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Loads the punch clock state from disk.
  ///
  /// Behavior:
  /// - If punched in on last quit: returns state with original startTime
  ///   so the controller can resume timing correctly.
  /// - If punched out: returns state with elapsed frozen at lastElapsedMs.
  /// - If no saved data: returns initial state.
  Future<PunchClockState> load() async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final punchedIn = prefs.getBool(_keyPunchedIn) ?? false;
    final startTimestampEpochMs = prefs.getInt(_keyStartTimestampEpochMs);
    final lastElapsedMs = prefs.getInt(_keyLastElapsedMs) ?? 0;
    final currentNote = prefs.getString(_keyCurrentNote) ?? '';

    // Reconstruct startTime from epoch milliseconds if it was saved.
    DateTime? startTime;
    if (startTimestampEpochMs != null) {
      startTime = DateTime.fromMillisecondsSinceEpoch(startTimestampEpochMs);
    }

    // If punched in, we need the startTime to compute current elapsed.
    // If punched out, elapsed is the frozen lastElapsedMs.
    Duration elapsed;
    if (punchedIn && startTime != null) {
      // Compute current elapsed from the original start time.
      // This ensures accurate timing even after app restart.
      elapsed = DateTime.now().difference(startTime);
    } else {
      elapsed = Duration(milliseconds: lastElapsedMs);
    }

    return PunchClockState(
      punchedIn: punchedIn,
      startTime: startTime,
      elapsed: elapsed,
      currentNote: currentNote,
    );
  }

  /// Saves the current punch clock state to disk.
  ///
  /// This should be called:
  /// - On punch in (save new startTime)
  /// - On punch out (save elapsed time)
  /// - On reset (clear all values)
  /// - Periodically while punched in (optional, for crash safety)
  Future<void> save(PunchClockState state) async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    await prefs.setBool(_keyPunchedIn, state.punchedIn);

    if (state.startTime != null) {
      await prefs.setInt(
        _keyStartTimestampEpochMs,
        state.startTime!.millisecondsSinceEpoch,
      );
    } else {
      await prefs.remove(_keyStartTimestampEpochMs);
    }

    await prefs.setInt(_keyLastElapsedMs, state.elapsed.inMilliseconds);

    if (state.currentNote.isNotEmpty) {
      await prefs.setString(_keyCurrentNote, state.currentNote);
    } else {
      await prefs.remove(_keyCurrentNote);
    }
  }

  /// Clears all saved punch clock data (current session only).
  /// Used by reset functionality.
  Future<void> clear() async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    await prefs.remove(_keyPunchedIn);
    await prefs.remove(_keyStartTimestampEpochMs);
    await prefs.remove(_keyLastElapsedMs);
    await prefs.remove(_keyCurrentNote);
  }

  /// Returns the storage key for a specific date's entries.
  String _entriesKeyForDate(DateTime date) {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return '$_keyEntriesPrefix$dateStr';
  }

  /// Loads time entries for a specific date.
  Future<List<TimeEntry>> loadEntriesForDate(DateTime date) async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final key = _entriesKeyForDate(date);
    final jsonStr = prefs.getString(key);

    if (jsonStr == null) {
      return [];
    }

    final List<dynamic> jsonList = jsonDecode(jsonStr) as List<dynamic>;
    final entries = jsonList
        .map((e) => TimeEntry.fromJson(e as Map<String, dynamic>))
        .toList();

    final sanitized = _sanitizeEntries(entries);
    if (sanitized.$2) {
      await saveEntriesForDate(date, sanitized.$1);
    }

    return sanitized.$1;
  }

  /// Saves time entries for a specific date.
  Future<void> saveEntriesForDate(DateTime date, List<TimeEntry> entries) async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final key = _entriesKeyForDate(date);
    final jsonList = entries.map((e) => e.toJson()).toList();
    await prefs.setString(key, jsonEncode(jsonList));
  }

  /// Adds a single entry for today.
  Future<void> addEntry(TimeEntry entry) async {
    final today = DateTime.now();
    final entries = await loadEntriesForDate(today);
    entries.add(entry);
    await saveEntriesForDate(today, entries);
  }

  /// Clears entries for a specific date.
  Future<void> clearEntriesForDate(DateTime date) async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final key = _entriesKeyForDate(date);
    await prefs.remove(key);
  }

  /// Computes total duration from a list of entries.
  Duration _computeTotal(List<TimeEntry> entries) {
    var total = Duration.zero;
    for (final entry in entries) {
      final duration = entry.duration;
      if (!duration.isNegative) {
        total += duration;
      }
    }
    return total;
  }

  /// Loads daily totals for the last N days (excluding today).
  /// Returns a list of (date, total) pairs, most recent first.
  Future<List<(DateTime, Duration)>> loadRecentDailyTotals(int days) async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final results = <(DateTime, Duration)>[];
    final today = DateTime.now();

    for (var i = 1; i <= days; i++) {
      final date = DateTime(today.year, today.month, today.day - i);
      final entries = await loadEntriesForDate(date);
      final total = _computeTotal(entries);
      results.add((date, total));
    }

    return results;
  }

  /// Fixes any invalid entries stored on disk where end < start.
  Future<void> cleanInvalidEntries() async {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('Repository not initialized. Call init() first.');
    }

    final keys = prefs.getKeys();
    for (final key in keys) {
      if (!key.startsWith(_keyEntriesPrefix)) {
        continue;
      }

      final jsonStr = prefs.getString(key);
      if (jsonStr == null) {
        continue;
      }

      final List<dynamic> jsonList = jsonDecode(jsonStr) as List<dynamic>;
      final entries = jsonList
          .map((e) => TimeEntry.fromJson(e as Map<String, dynamic>))
          .toList();

      final sanitized = _sanitizeEntries(entries);
      if (sanitized.$2) {
        final jsonList = sanitized.$1.map((e) => e.toJson()).toList();
        await prefs.setString(key, jsonEncode(jsonList));
      }
    }
  }

  (List<TimeEntry>, bool) _sanitizeEntries(List<TimeEntry> entries) {
    var changed = false;
    final sanitized = <TimeEntry>[];

    for (final entry in entries) {
      if (entry.endTime.isBefore(entry.startTime)) {
        sanitized.add(entry.copyWith(endTime: entry.startTime));
        changed = true;
      } else {
        sanitized.add(entry);
      }
    }

    return (sanitized, changed);
  }
}
