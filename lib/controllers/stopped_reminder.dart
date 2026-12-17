import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/dock_service.dart';
import 'punch_clock_controller.dart';

/// How long punched out before the "timer is off" reminder fires.
const Duration stoppedReminderInterval = Duration(hours: 1);

/// Watches the punch clock and, when it has been stopped (punched out) for
/// longer than [stoppedReminderInterval]:
///
/// - reports the state through [onStoppedOverHour] so the menu bar item can
///   flash green, and
/// - bounces the Dock icon (once when the threshold is crossed, then again
///   every hour while the clock stays stopped) as a reminder that the timer
///   is off.
class StoppedReminder {
  final PunchClockController _punchController;
  final DockService _dockService;
  final DateTime Function() _clock;

  /// Called whenever the over-an-hour state changes.
  final void Function(bool active) onStoppedOverHour;

  late bool _punchedIn;
  late DateTime _stateSince;
  DateTime? _lastBounce;
  bool _active = false;
  Timer? _timer;

  StoppedReminder({
    required PunchClockController punchController,
    required DockService dockService,
    required this.onStoppedOverHour,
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
    _lastBounce = null;
    // Punching back in clears the green flash immediately.
    if (punchedIn && _active) {
      _active = false;
      onStoppedOverHour(false);
    }
  }

  /// Updates the over-an-hour alert and bounces the Dock icon when due.
  @visibleForTesting
  void check() {
    final now = _clock();
    final overHour =
        !_punchedIn && now.difference(_stateSince) >= stoppedReminderInterval;

    if (overHour != _active) {
      _active = overHour;
      onStoppedOverHour(overHour);
    }

    if (overHour) {
      final last = _lastBounce;
      if (last == null || now.difference(last) >= stoppedReminderInterval) {
        _lastBounce = now;
        unawaited(_dockService.requestAttention());
      }
    }
  }

  /// Stops watching.
  void dispose() {
    _timer?.cancel();
    _punchController.removeListener(_onPunchClockChanged);
  }
}
