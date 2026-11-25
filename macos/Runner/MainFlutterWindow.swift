import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerDockChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// Lets Dart bounce the Dock icon until the user activates the app.
  private func registerDockChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "clockin/dock", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "requestAttention":
        NSApp.requestUserAttention(.criticalRequest)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
