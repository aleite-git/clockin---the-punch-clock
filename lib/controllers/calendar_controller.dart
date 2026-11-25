import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/day_summary.dart';
import '../models/manual_entry.dart';
import '../models/time_entry.dart';
import '../repositories/manual_entry_repository.dart';
import '../repositories/punch_clock_repository.dart';
import 'punch_clock_controller.dart';

/// How far back the streak search goes before giving up.
const int _maxStreakDays = 3650;

/// Counts consecutive green days walking backwards from [start].
///
/// Weekend days that are not green are skipped instead of breaking the
/// streak; green weekend days still count.
Future<int> countStreakBackFrom(
  DateTime start,
  Future<Duration> Function(DateTime date) totalFor,
) async {
  var streak = 0;
  for (var i = 0; i < _maxStreakDays; i++) {
    final date = DateTime(start.year, start.month, start.day - i);
    final total = await totalFor(date);
    if (levelFor(total) == DayLevel.green) {
      streak++;
    } else if (!_isWeekend(date)) {
      break;
    }
  }
  return streak;
}

bool _isWeekend(DateTime date) =>
    date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Controller for the calendar: per-day totals, the streak, and manual
/// activity entries.
///
/// Past days are loaded from storage. Today is computed live from the punch
/// clock so a running session is reflected immediately.
class CalendarController extends ChangeNotifier {
  final PunchClockRepository _punchRepository;
  final ManualEntryRepository _manualRepository;
  final PunchClockController _punchController;
  final DateTime Function() _clock;

  late DateTime _visibleMonth;
  late DateTime _today;
  final Map<DateTime, DaySummary> _summaries = {};
  List<ManualEntry> _todayManual = const [];
  int _streakBeforeToday = 0;

  CalendarController({
    required PunchClockRepository punchRepository,
    required ManualEntryRepository manualRepository,
    required PunchClockController punchController,
    DateTime Function()? clock,
  }) : _punchRepository = punchRepository,
       _manualRepository = manualRepository,
       _punchController = punchController,
       _clock = clock ?? DateTime.now {
    _today = _dateOnly(_clock());
    _visibleMonth = DateTime(_today.year, _today.month);
  }

  /// Loads data. Call once after the punch clock controller is initialized.
  Future<void> initialize() async {
    await _manualRepository.init();
    _punchController.addListener(_onPunchClockChanged);
    await refresh();
  }

  /// First day of the month being displayed.
  DateTime get visibleMonth => _visibleMonth;

  /// Whether the visible month is the current month.
  bool get isCurrentMonth =>
      _visibleMonth.year == _today.year && _visibleMonth.month == _today.month;

  /// Current streak of green days, including today once it turns green.
  int get streak {
    final todayGreen = summaryFor(_today)!.level == DayLevel.green;
    return _streakBeforeToday + (todayGreen ? 1 : 0);
  }

  /// Whether [date] is today.
  bool isToday(DateTime date) => _isSameDay(date, _today);

  /// Whether [date] is after today.
  bool isFuture(DateTime date) => _dateOnly(date).isAfter(_today);

  /// Summary for [date], or null for future days and days not loaded.
  DaySummary? summaryFor(DateTime date) {
    if (isToday(date)) {
      return DaySummary(
        date: _today,
        tracked: _liveTrackedToday(),
        manualEntries: _todayManual,
      );
    }
    return _summaries[_dateOnly(date)];
  }

  /// Shows the previous month.
  Future<void> previousMonth() async {
    _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
    notifyListeners();
    await _loadVisibleMonth();
  }

  /// Shows the next month, up to the current one.
  Future<void> nextMonth() async {
    if (isCurrentMonth) return;
    _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
    notifyListeners();
    await _loadVisibleMonth();
  }

  /// Adds a manual entry to [date].
  Future<void> addManualEntry(
    DateTime date,
    Duration duration,
    String note,
  ) async {
    if (isFuture(date) || duration <= Duration.zero) return;
    final entries = _manualRepository.loadForDate(date)
      ..add(
        ManualEntry(
          id: _clock().millisecondsSinceEpoch,
          duration: duration,
          note: note.trim(),
        ),
      );
    await _manualRepository.saveForDate(date, entries);
    await _reloadDay(date);
  }

  /// Removes the manual entry with [id] from [date].
  Future<void> removeManualEntry(DateTime date, int id) async {
    final entries = _manualRepository.loadForDate(date)
      ..removeWhere((e) => e.id == id);
    await _manualRepository.saveForDate(date, entries);
    await _reloadDay(date);
  }

  /// Reloads the visible month and the streak from storage.
  Future<void> refresh() async {
    _today = _dateOnly(_clock());
    _todayManual = _manualRepository.loadForDate(_today);
    await _loadVisibleMonth();
    await _loadStreak();
  }

  void _onPunchClockChanged() {
    if (!_isSameDay(_clock(), _today)) {
      unawaited(refresh());
    }
  }

  Duration _liveTrackedToday() {
    final state = _punchController.state;
    var tracked = Duration.zero;
    final entriesDate = state.entriesDate;
    if (entriesDate != null && _isSameDay(entriesDate, _today)) {
      tracked += _sumEntries(state.todayEntries);
    }
    if (state.punchedIn) {
      tracked += state.elapsed;
    }
    return tracked;
  }

  Future<DaySummary> _loadDay(DateTime date) async {
    final entries = await _punchRepository.loadEntriesForDate(date);
    return DaySummary(
      date: _dateOnly(date),
      tracked: _sumEntries(entries),
      manualEntries: _manualRepository.loadForDate(date),
    );
  }

  Future<void> _reloadDay(DateTime date) async {
    if (isToday(date)) {
      _todayManual = _manualRepository.loadForDate(date);
    } else {
      _summaries[_dateOnly(date)] = await _loadDay(date);
      await _loadStreak();
    }
    notifyListeners();
  }

  Future<void> _loadVisibleMonth() async {
    final month = _visibleMonth;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(month.year, month.month, day);
      if (!date.isBefore(_today)) break;
      _summaries[date] = await _loadDay(date);
    }
    notifyListeners();
  }

  Future<void> _loadStreak() async {
    final yesterday = DateTime(_today.year, _today.month, _today.day - 1);
    _streakBeforeToday = await countStreakBackFrom(
      yesterday,
      (date) async => (await _loadDay(date)).total,
    );
    notifyListeners();
  }

  static Duration _sumEntries(List<TimeEntry> entries) {
    var total = Duration.zero;
    for (final entry in entries) {
      if (!entry.duration.isNegative) total += entry.duration;
    }
    return total;
  }

  @override
  void dispose() {
    _punchController.removeListener(_onPunchClockChanged);
    super.dispose();
  }
}
