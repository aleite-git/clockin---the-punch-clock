/// Abstraction layer for macOS menu bar / status bar integration.
import 'package:flutter/services.dart';
///
/// V2 STATUS BAR HOOK:
/// This interface provides a clean integration point for future menu bar
/// functionality. When we implement the status bar feature:
///
/// 1. Create a new class implementing StatusBarUpdater (e.g., MacOSStatusBarUpdater)
/// 2. Use platform channels to communicate with native macOS code
/// 3. The native code will update NSStatusItem in the menu bar
/// 4. Replace NoOpStatusBarUpdater injection in main.dart
///
/// The controller already calls update() on every state change and timer tick,
/// so the status bar will automatically stay in sync with no additional work.
///
/// Example future implementation:
/// ```dart
/// class MacOSStatusBarUpdater implements StatusBarUpdater {
///   static const _channel = MethodChannel('com.example.clockin/statusbar');
///
///   @override
///   void update({required bool punchedIn, required Duration elapsed}) {
///     _channel.invokeMethod('updateStatusBar', {
///       'punchedIn': punchedIn,
///       'elapsed': _formatDuration(elapsed),
///     });
///   }
///
///   String _formatDuration(Duration d) {
///     // Format HH:MM:SS
///   }
/// }
/// ```
abstract class StatusBarUpdater {
  /// Called by the controller whenever the punch clock state changes
  /// or the timer ticks.
  ///
  /// Parameters:
  /// - [punchedIn]: Current working status
  /// - [elapsed]: Current elapsed time
  ///
  /// Implementations should use this to update external UI elements
  /// like the macOS menu bar icon/title.
  void update({
    required bool punchedIn,
    required Duration elapsed,
  });

  /// Called when the app is shutting down or the controller is disposed.
  /// Implementations can use this to clean up resources.
  void dispose() {}
}

/// No-op implementation that does nothing.
///
/// Used on platforms without native status bar support (and in tests).
class NoOpStatusBarUpdater implements StatusBarUpdater {
  @override
  void update({
    required bool punchedIn,
    required Duration elapsed,
  }) {
    // Intentionally empty.
  }

  @override
  void dispose() {
    // Nothing to clean up in no-op implementation.
  }
}

/// macOS implementation that shows the elapsed session time as a
/// menu bar (status bar) item via the 'clockin/statusbar' platform channel.
class MacOsStatusBarUpdater implements StatusBarUpdater {
  static const _channel = MethodChannel('clockin/statusbar');

  MacOsStatusBarUpdater() {
    // Create the status item up front so it appears once punching in.
    _invoke('create');
  }

  @override
  void update({required bool punchedIn, required Duration elapsed}) {
    if (!punchedIn) {
      // Hide the item when not working.
      _invoke('hide');
      return;
    }
    _invoke('update', {'title': _formatDuration(elapsed)});
  }

  @override
  void dispose() {
    _invoke('remove');
  }

  void _invoke(String method, [Map<String, dynamic>? args]) {
    _channel.invokeMethod(method, args).catchError((_) {});
  }

  /// Formats a duration as H:MM:SS, or MM:SS when under an hour.
  static String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}
