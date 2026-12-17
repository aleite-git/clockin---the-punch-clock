import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../services/dock_service.dart';
import 'punch_clock_controller.dart';

/// How long the main clock may run continuously before a presence check.
const Duration presenceCheckAfter = Duration(hours: 3);

/// How long the user has to acknowledge (click the app) before we assume
/// they are no longer at the computer.
const Duration presenceAckWindow = Duration(hours: 1);

/// How often the Dock icon bounces during a presence check.
const Duration presenceBounceInterval = Duration(minutes: 10);

/// After the main clock runs continuously for [presenceCheckAfter], pauses it
/// and bounces the Dock icon every [presenceBounceInterval] to check the
/// user is still at the computer.
///
/// If the user clicks the app within [presenceAckWindow], the clock resumes.
/// Otherwise the bouncing stops after [presenceAckWindow] and the clock
/// stays stopped — the user is assumed to be no longer present.
class PresenceCheck {
  final PunchClockController _punchController;
  final DockService _dockService;
  final DateTime Function() _clock;

  bool _punchedIn = false;
  DateTime? _runningSince;
  bool _checking = false;
  late DateTime _checkSince;
  DateTime? _lastBounce;
  Timer? _timer;
  AppLifecycleListener? _lifecycleListener;

  PresenceCheck({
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
    _runningSince = state.punchedIn ? state.startTime ?? _clock() : null;
    _punchController.addListener(_onPunchClockChanged);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => check());
    // A click on the app counts as "I'm still here".
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
    _lifecycleListener = AppLifecycleListener(onResume: acknowledge);
  }

  void _onPunchClockChanged() {
    final punchedIn = _punchController.state.punchedIn;
    if (punchedIn == _punchedIn) return;
    _punchedIn = punchedIn;
    _runningSince = punchedIn ? _clock() : null;
  }

  void _onPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent) acknowledge();
  }

  /// Acknowledges a presence check: resume the paused clock.
  void acknowledge() {
    if (!_checking) return;
    _checking = false;
    _punchController.punchIn();
  }

  /// Pauses the clock when the 3h threshold is hit; bounces the Dock icon
  /// during the check; ends the check after the ack window.
  @visibleForTesting
  void check() {
    final now = _clock();

    if (!_checking) {
      final since = _runningSince;
      if (since != null && now.difference(since) >= presenceCheckAfter) {
        _checking = true;
        _checkSince = now;
        _lastBounce = null;
        _punchController.punchOut(); // Pause the clock.
      }
    }

    if (_checking) {
      if (now.difference(_checkSince) >= presenceAckWindow) {
        // No acknowledgment: assume the user is away, clock stays stopped.
        _checking = false;
      } else {
        final last = _lastBounce;
        if (last == null || now.difference(last) >= presenceBounceInterval) {
          _lastBounce = now;
          unawaited(_dockService.requestAttention());
        }
      }
    }
  }

  /// Stops watching.
  void dispose() {
    _timer?.cancel();
    _punchController.removeListener(_onPunchClockChanged);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointerEvent);
    _lifecycleListener?.dispose();
  }
}
