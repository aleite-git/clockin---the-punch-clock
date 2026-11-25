import 'manual_entry.dart';

/// Days at or above this total are green and count toward the streak.
const Duration greenThreshold = Duration(hours: 6);

/// Days below this total (with any time logged) are red.
const Duration redThreshold = Duration(hours: 2);

/// Color level of a day in the calendar.
enum DayLevel {
  /// Nothing logged.
  none,

  /// Below [redThreshold].
  red,

  /// From [redThreshold] up to [greenThreshold].
  yellow,

  /// At or above [greenThreshold].
  green,
}

/// Returns the color level for a day's total.
DayLevel levelFor(Duration total) {
  if (total <= Duration.zero) return DayLevel.none;
  if (total < redThreshold) return DayLevel.red;
  if (total < greenThreshold) return DayLevel.yellow;
  return DayLevel.green;
}

/// Everything logged on a single day.
class DaySummary {
  /// The day (time of day is ignored).
  final DateTime date;

  /// Time tracked with the punch clock.
  final Duration tracked;

  /// Activities entered by hand.
  final List<ManualEntry> manualEntries;

  const DaySummary({
    required this.date,
    required this.tracked,
    this.manualEntries = const [],
  });

  /// Sum of all manual entries.
  Duration get manualTotal =>
      manualEntries.fold(Duration.zero, (sum, e) => sum + e.duration);

  /// Tracked plus manual time.
  Duration get total => tracked + manualTotal;

  /// Color level for this day.
  DayLevel get level => levelFor(total);
}
