import 'package:flutter/services.dart';

/// Gets the user's attention through the macOS Dock icon.
class DockService {
  static const MethodChannel _channel = MethodChannel('clockin/dock');

  /// Bounces the Dock icon until the app is activated.
  ///
  /// macOS only bounces while the app is not active. Does nothing on
  /// platforms without the native handler.
  Future<void> requestAttention() async {
    try {
      await _channel.invokeMethod<void>('requestAttention');
    } on MissingPluginException {
      // Not running on macOS (e.g. tests).
    }
  }
}
