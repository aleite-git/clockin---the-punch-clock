import 'time_entry.dart';

/// Represents a daily total for history display.
class DailyTotal {
  final DateTime date;
  final Duration total;

  const DailyTotal({required this.date, required this.total});
}

/// Immutable state object representing the current punch clock status.
///
/// This model holds all the data needed to:
/// 1. Display the current state in the UI (punchedIn, elapsed)
/// 2. Compute accurate elapsed time from startTime
/// 3. Persist and restore state across app restarts
/// 4. Track completed sessions for the current day
/// 5. Show history of last 7 days totals
class PunchClockState {
  /// Whether the user is currently punched in (working).
  final bool punchedIn;

  /// The timestamp when the user punched in.
  /// Null when not punched in.
  /// Used to compute elapsed time accurately: elapsed = now - startTime.
  final DateTime? startTime;

  /// The accumulated elapsed time for the current session.
  /// When punched in: this is continuously updated by the controller.
  /// When punched out: this freezes at the last computed value.
  final Duration elapsed;

  /// List of completed time entries for today.
  final List<TimeEntry> todayEntries;

  /// The date these entries belong to (yyyy-MM-dd format comparison).
  final DateTime? entriesDate;

  /// Daily totals for the last 7 days (excluding today).
  final List<DailyTotal> recentDailyTotals;

  /// Description of the current session, attached to its entry on punch out.
  final String currentNote;

  const PunchClockState({
    required this.punchedIn,
    this.startTime,
    required this.elapsed,
    this.todayEntries = const [],
    this.entriesDate,
    this.recentDailyTotals = const [],
    this.currentNote = '',
  });

  /// Computes the total time worked today (all completed entries).
  Duration get totalToday {
    var total = Duration.zero;
    for (final entry in todayEntries) {
      total += entry.duration;
    }
    return total;
  }

  /// Initial state: not punched in, no start time, zero elapsed.
  factory PunchClockState.initial() {
    return PunchClockState(
      punchedIn: false,
      startTime: null,
      elapsed: Duration.zero,
      todayEntries: const [],
      entriesDate: null,
      recentDailyTotals: const [],
    );
  }

  /// Creates a copy with optional field overrides.
  PunchClockState copyWith({
    bool? punchedIn,
    DateTime? startTime,
    Duration? elapsed,
    bool clearStartTime = false,
    List<TimeEntry>? todayEntries,
    DateTime? entriesDate,
    bool clearEntriesDate = false,
    List<DailyTotal>? recentDailyTotals,
    String? currentNote,
  }) {
    return PunchClockState(
      punchedIn: punchedIn ?? this.punchedIn,
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      elapsed: elapsed ?? this.elapsed,
      todayEntries: todayEntries ?? this.todayEntries,
      entriesDate: clearEntriesDate ? null : (entriesDate ?? this.entriesDate),
      recentDailyTotals: recentDailyTotals ?? this.recentDailyTotals,
      currentNote: currentNote ?? this.currentNote,
    );
  }

  @override
  String toString() {
    return 'PunchClockState(punchedIn: $punchedIn, startTime: $startTime, elapsed: $elapsed, entries: ${todayEntries.length})';
  }
}
