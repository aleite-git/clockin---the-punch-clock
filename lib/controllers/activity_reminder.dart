import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/dock_service.dart';
import 'punch_clock_controller.dart';

/// How long in one state (punched in or out) before a reminder.
const Duration reminderInterval = Duration(minutes: 45);

/// Reminders only fire from this hour (inclusive)...
const int reminderStartHour = 9;

/// ...until this hour (exclusive).
const int reminderEndHour = 19;

/// Bounces the Dock icon when the user has been punched in, or punched out,
/// for longer than [reminderInterval] during working hours.
///
/// Repeats every [reminderInterval] while the state stays the same.
class ActivityReminder {
  final PunchClockController _punchController;
  final DockService _dockService;
  final DateTime Function() _clock;

  late bool _punchedIn;
  late DateTime _stateSince;
  DateTime? _lastReminder;
  Timer? _timer;

  ActivityReminder({
    required PunchClockController punchController,
    required DockService dockService,
    DateTime Function()? clock,
  }) : _punchController = punchController,
       _dockService = dockService,
       _clock = clock ?? DateTime.now;

  /// Starts watching. Call after the punch clock controller is initialized.
  void start() {
    final state = _punchController.state;
    _punchedIn = state.punchedIn;
    _stateSince = _initialStateSince();
    _punchController.addListener(_onPunchClockChanged);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => check());
  }

  /// When the current state began, as best as can be told at startup.
  DateTime _initialStateSince() {
    final state = _punchController.state;
    final startTime = state.startTime;
    if (state.punchedIn && startTime != null) return startTime;

    // Punched out: use the end of today's last session, if any.
    final now = _clock();
    final entriesDate = state.entriesDate;
    final sameDay =
        entriesDate != null &&
        entriesDate.year == now.year &&
        entriesDate.month == now.month &&
        entriesDate.day == now.day;
    if (sameDay && state.todayEntries.isNotEmpty) {
      return state.todayEntries.last.endTime;
    }
    return now;
  }

  void _onPunchClockChanged() {
    final punchedIn = _punchController.state.punchedIn;
    if (punchedIn == _punchedIn) return;
    _punchedIn = punchedIn;
    _stateSince = _clock();
    _lastReminder = null;
  }

  /// Bounces the Dock icon if a reminder is due.
  @visibleForTesting
  void check() {
    final now = _clock();
    if (now.hour < reminderStartHour || now.hour >= reminderEndHour) return;
    if (now.difference(_stateSince) < reminderInterval) return;

    final last = _lastReminder;
    if (last != null && now.difference(last) < reminderInterval) return;

    _lastReminder = now;
    unawaited(_dockService.requestAttention());
  }

  /// Stops watching.
  void dispose() {
    _timer?.cancel();
    _punchController.removeListener(_onPunchClockChanged);
  }
}
