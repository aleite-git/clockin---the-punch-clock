import 'dart:async';

import 'package:flutter/foundation.dart';

import '../repositories/pomodoro_settings_repository.dart';

/// Default length of a pomodoro session, in minutes.
const int defaultPomodoroMinutes = 20;

/// Maximum length of a pomodoro session, in minutes.
const int maxPomodoroMinutes = 999;

/// Controller for a small countdown timer, independent of the punch clock.
///
/// Like the punch clock, remaining time is always computed from a fixed end
/// time rather than by decrementing a counter, so it stays accurate when
/// ticks are delayed (e.g. system sleep).
class PomodoroController extends ChangeNotifier {
  /// Called once when a countdown reaches zero.
  final VoidCallback? onComplete;

  final PomodoroSettingsRepository _settings;

  /// Returns the current time. Injectable for tests.
  final DateTime Function() _clock;

  int _minutes = defaultPomodoroMinutes;
  DateTime? _endTime;
  Duration _remaining = const Duration(minutes: defaultPomodoroMinutes);
  Timer? _timer;

  PomodoroController({
    required PomodoroSettingsRepository settings,
    this.onComplete,
    DateTime Function()? clock,
  }) : _settings = settings,
       _clock = clock ?? DateTime.now;

  /// Loads the saved session length. Call once before use.
  Future<void> initialize() async {
    await _settings.init();
    final saved = _settings.loadMinutes();
    if (saved != null) {
      _minutes = saved.clamp(1, maxPomodoroMinutes);
      _remaining = Duration(minutes: _minutes);
    }
  }

  /// Configured session length in minutes.
  int get minutes => _minutes;

  /// Time left in the current session, or the full length when idle.
  Duration get remaining => _remaining;

  /// Whether a countdown is in progress.
  bool get isRunning => _endTime != null;

  /// Fraction of the session completed, from 0.0 to 1.0.
  double get progress {
    if (!isRunning) return 0;
    final totalMs = Duration(minutes: _minutes).inMilliseconds;
    return (1 - _remaining.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  /// Sets and persists the session length. Ignored while running.
  void setMinutes(int minutes) {
    if (isRunning) return;
    final clamped = minutes.clamp(1, maxPomodoroMinutes);
    if (clamped == _minutes) return;
    _minutes = clamped;
    _remaining = Duration(minutes: _minutes);
    notifyListeners();
    unawaited(_settings.saveMinutes(_minutes));
  }

  /// Starts a countdown, or cancels the current one.
  void toggle() {
    if (isRunning) {
      cancel();
    } else {
      start();
    }
  }

  /// Starts a countdown of [minutes].
  void start() {
    _endTime = _clock().add(Duration(minutes: _minutes));
    _remaining = Duration(minutes: _minutes);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
  }

  /// Cancels the countdown without firing [onComplete].
  void cancel() {
    _stop();
    notifyListeners();
  }

  /// Restarts the countdown from the full session length,
  /// whether or not one is currently running.
  void restart() {
    start();
  }

  /// Recomputes remaining time and completes the session when it hits zero.
  @visibleForTesting
  void tick() {
    final endTime = _endTime;
    if (endTime == null) return;

    final left = endTime.difference(_clock());
    if (left <= Duration.zero) {
      _stop();
      notifyListeners();
      onComplete?.call();
      return;
    }

    _remaining = left;
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _endTime = null;
    _remaining = Duration(minutes: _minutes);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
