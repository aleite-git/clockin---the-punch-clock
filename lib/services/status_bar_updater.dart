/// Abstraction layer for macOS menu bar / status bar integration.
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
/// This is the default implementation used until status bar integration
/// is implemented in v2. It satisfies the interface contract while
/// having zero overhead.
class NoOpStatusBarUpdater implements StatusBarUpdater {
  @override
  void update({
    required bool punchedIn,
    required Duration elapsed,
  }) {
    // Intentionally empty.
    // In v2, this will be replaced with MacOSStatusBarUpdater
    // that updates the menu bar via platform channels.
  }

  @override
  void dispose() {
    // Nothing to clean up in no-op implementation.
  }
}
