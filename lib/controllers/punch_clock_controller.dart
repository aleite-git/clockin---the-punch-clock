import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/punch_clock_state.dart' show PunchClockState, DailyTotal;
import '../models/time_entry.dart';
import '../repositories/punch_clock_repository.dart';
import '../services/sound_service.dart';
import '../services/status_bar_updater.dart';

/// Controller that manages punch clock state, timer lifecycle, and persistence.
///
/// ARCHITECTURE:
/// - Extends ChangeNotifier for reactive UI updates
/// - Owns the Timer that ticks every second while punched in
/// - Delegates persistence to PunchClockRepository
/// - Notifies StatusBarUpdater on every state change (v2 hook)
///
/// TIMER LOGIC:
/// We use a periodic timer that fires every second. On each tick, we compute
/// elapsed time as: DateTime.now().difference(startTime).
///
/// IMPORTANT: We do NOT increment a counter. Instead, we always compute from
/// the original startTime. This ensures:
/// 1. Accuracy is maintained even if ticks are delayed (system sleep, etc.)
/// 2. After app restart, we resume correctly from the saved startTime
/// 3. No drift accumulates over long running sessions
///
/// PERSISTENCE:
/// - On punch in: save immediately (captures startTime)
/// - On punch out: save immediately (freezes elapsed)
/// - On reset: clear all saved data
/// - The repository handles all SharedPreferences operations
class PunchClockController extends ChangeNotifier {
  final PunchClockRepository _repository;
  final StatusBarUpdater _statusBarUpdater;
  final SoundService _soundService;

  PunchClockState _state = PunchClockState.initial();
  Timer? _timer;
  bool _initialized = false;

  PunchClockController({
    required PunchClockRepository repository,
    required StatusBarUpdater statusBarUpdater,
    required SoundService soundService,
  })  : _repository = repository,
        _statusBarUpdater = statusBarUpdater,
        _soundService = soundService;

  /// Whether sound is muted.
  bool get isMuted => _soundService.isMuted;

  /// Toggles mute state.
  void toggleMute() {
    _soundService.toggleMute();
    notifyListeners();
  }

  /// Current state (read-only access for UI).
  PunchClockState get state => _state;

  /// Whether the controller has loaded initial state from disk.
  bool get isInitialized => _initialized;

  /// Initializes the controller by loading persisted state.
  ///
  /// Must be called once at app startup, before using other methods.
  /// If the user was punched in when they quit, this will:
  /// 1. Restore the original startTime
  /// 2. Compute correct elapsed from that startTime
  /// 3. Start the timer to continue updating
  /// 4. Load today's time entries
  /// 5. Load recent daily totals for history
  Future<void> initialize() async {
    await _repository.init();
    _state = await _repository.load();

    final now = DateTime.now();

    // One-time cleanup for invalid stored entries (end < start).
    await _repository.cleanInvalidEntries();

    // If we are still punched in and crossed midnight while the app was closed,
    // split the session so today's timer starts from 00:00.
    if (_state.punchedIn &&
        _state.startTime != null &&
        !_isSameDay(_state.startTime!, now)) {
      await _handleMidnightRollover(now);
    }

    // Load today's entries.
    final today = now;
    final todayEntries = await _repository.loadEntriesForDate(today);

    // Load last 7 days totals.
    final recentTotals = await _loadRecentDailyTotals();

    _state = _state.copyWith(
      todayEntries: todayEntries,
      entriesDate: today,
      recentDailyTotals: recentTotals,
    );

    _initialized = true;

    // If we were punched in when the app was closed, resume the timer.
    if (_state.punchedIn) {
      _startTimer();
    }

    // Notify status bar of initial state.
    _notifyStatusBar();
    notifyListeners();
  }

  /// Loads recent daily totals from repository.
  Future<List<DailyTotal>> _loadRecentDailyTotals() async {
    final rawTotals = await _repository.loadRecentDailyTotals(7);
    return rawTotals
        .map((t) => DailyTotal(date: t.$1, total: t.$2))
        .toList();
  }

  /// Toggles between punched in and punched out states.
  ///
  /// Punch In:
  /// - Sets punchedIn = true
  /// - Records current time as startTime
  /// - Starts the 1-second timer
  /// - Persists immediately
  ///
  /// Punch Out:
  /// - Sets punchedIn = false
  /// - Freezes elapsed at current value
  /// - Stops the timer
  /// - Persists immediately
  void toggle() {
    if (_state.punchedIn) {
      punchOut();
    } else {
      punchIn();
    }
  }

  /// Punches in if not already working. No-op otherwise.
  void punchIn() {
    if (_state.punchedIn) return;
    _soundService.playDing();
    _punchIn();
  }

  /// Punches out if currently working. No-op otherwise.
  void punchOut() {
    if (!_state.punchedIn) return;
    _soundService.playDing();
    _punchOut();
  }

  /// Explicitly punch in (start working).
  void _punchIn() {
    final now = DateTime.now();
    _state = _state.copyWith(
      punchedIn: true,
      startTime: now,
      elapsed: Duration.zero,
    );

    _startTimer();
    _persist();
    _notifyStatusBar();
    notifyListeners();
  }

  /// Explicitly punch out (stop working).
  void _punchOut() {
    final now = DateTime.now();
    final startTime = _state.startTime;

    // Compute final elapsed before stopping.
    if (startTime != null) {
      final elapsed = now.difference(startTime);

      // Create a new time entry for this session.
      final entry = _safeTimeEntry(startTime, now, _state.currentNote);

      // Check if we need to clear entries for a new day.
      final updatedEntries = _getUpdatedEntriesForToday();
      updatedEntries.add(entry);

      _state = _state.copyWith(
        punchedIn: false,
        elapsed: elapsed,
        clearStartTime: true,
        todayEntries: updatedEntries,
        entriesDate: now,
        currentNote: '',
      );

      // Save the entry to disk.
      _repository.saveEntriesForDate(now, updatedEntries);
    } else {
      _state = _state.copyWith(punchedIn: false, clearStartTime: true);
    }

    _stopTimer();
    _persist();
    _notifyStatusBar();
    notifyListeners();
  }

  /// Returns today's entries, clearing them if a new day has started.
  List<TimeEntry> _getUpdatedEntriesForToday() {
    final now = DateTime.now();
    final entriesDate = _state.entriesDate;

    // If entries are from a different day, start fresh.
    if (entriesDate == null || !_isSameDay(entriesDate, now)) {
      return [];
    }

    return List<TimeEntry>.from(_state.todayEntries);
  }

  /// Checks if two dates are the same day.
  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Sets the description for the current session.
  ///
  /// The note is trimmed, capped at [TimeEntry.maxNoteLength] characters, and
  /// attached to the session's entry on punch out.
  void setCurrentNote(String note) {
    final normalized = TimeEntry.normalizeNote(note);
    if (normalized == _state.currentNote) {
      return;
    }
    _state = _state.copyWith(currentNote: normalized);
    _persist();
    notifyListeners();
  }

  /// Updates the description of today's completed entry at [index].
  Future<void> updateEntryNote(int index, String note) async {
    final entries = _getUpdatedEntriesForToday();
    if (index < 0 || index >= entries.length) {
      return;
    }
    entries[index] = entries[index].copyWith(
      note: TimeEntry.normalizeNote(note),
    );
    _state = _state.copyWith(todayEntries: entries);
    notifyListeners();
    await _repository.saveEntriesForDate(DateTime.now(), entries);
  }

  /// Resets the punch clock to initial state.
  ///
  /// - Sets punched out
  /// - Clears start time
  /// - Resets elapsed to 00:00:00
  /// - Clears all persisted data
  void reset() {
    _stopTimer();
    _state = PunchClockState.initial();
    _repository.clear();
    _notifyStatusBar();
    notifyListeners();
  }

  /// Starts the periodic timer.
  ///
  /// TIMER IMPLEMENTATION NOTES:
  /// - Fires every 1 second
  /// - Each tick recomputes elapsed from startTime (not incrementing)
  /// - Minimal CPU usage: only a simple DateTime subtraction
  /// - Timer is automatically canceled when punched out or disposed
  void _startTimer() {
    _stopTimer(); // Ensure no duplicate timers
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _onTimerTick();
    });
  }

  /// Stops the periodic timer.
  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  /// Called on each timer tick (every second while punched in).
  ///
  /// CRITICAL: We compute elapsed as DateTime.now() - startTime.
  /// This avoids drift and ensures accuracy even after app restarts.
  /// Also checks for midnight to clear the entries list for a new day.
  Future<void> _onTimerTick() async {
    if (!_state.punchedIn || _state.startTime == null) {
      return;
    }

    final now = DateTime.now();

    // Check for midnight based on startTime, not entriesDate.
    if (!_isSameDay(_state.startTime!, now)) {
      await _handleMidnightRollover(now);
    } else {
      // Recompute elapsed from the original startTime.
      // This ensures accuracy even if ticks are delayed.
      _state = _state.copyWith(elapsed: now.difference(_state.startTime!));
    }

    _notifyStatusBar();
    notifyListeners();
  }

  /// Handles midnight rollover: splits the session at midnight,
  /// saves the previous day's portion, and restarts timing for the new day.
  Future<void> _handleMidnightRollover(DateTime now) async {
    final previousStartTime = _state.startTime;
    if (previousStartTime == null) return;

    // Split the running session into per-day entries up to today.
    var segmentStart = previousStartTime;
    final todayStart = DateTime(now.year, now.month, now.day);

    while (segmentStart.isBefore(todayStart)) {
      final dayStart = DateTime(
        segmentStart.year,
        segmentStart.month,
        segmentStart.day,
      );
      final nextDayStart = dayStart.add(const Duration(days: 1));
      final endOfDay = nextDayStart.subtract(const Duration(milliseconds: 1));

      final entry = _safeTimeEntry(segmentStart, endOfDay, _state.currentNote);
      final dayEntries = await _repository.loadEntriesForDate(dayStart);
      dayEntries.add(entry);
      await _repository.saveEntriesForDate(dayStart, dayEntries);

      segmentStart = nextDayStart;
    }

    // Reload daily totals (which now includes yesterday).
    final recentTotals = await _loadRecentDailyTotals();

    // Update state: reset startTime to midnight, elapsed to time since midnight.
    _state = _state.copyWith(
      startTime: todayStart,
      elapsed: now.difference(todayStart),
      todayEntries: const [],
      entriesDate: now,
      recentDailyTotals: recentTotals,
    );

    // Persist the new start time.
    await _persist();

    notifyListeners();
  }

  TimeEntry _safeTimeEntry(DateTime startTime, DateTime endTime, String note) {
    return TimeEntry(
      startTime: startTime,
      endTime: endTime.isBefore(startTime) ? startTime : endTime,
      note: note,
    );
  }

  /// Persists current state to disk.
  Future<void> _persist() async {
    await _repository.save(_state);
  }

  /// Notifies the status bar updater of current state.
  ///
  /// V2 STATUS BAR INTEGRATION POINT:
  /// This method is called on every state change and timer tick.
  /// When we implement the actual status bar, it will automatically
  /// receive updates without any changes to this controller.
  void _notifyStatusBar() {
    _statusBarUpdater.update(
      punchedIn: _state.punchedIn,
      elapsed: _state.elapsed,
    );
  }

  @override
  void dispose() {
    _stopTimer();
    _statusBarUpdater.dispose();
    super.dispose();
  }
}
