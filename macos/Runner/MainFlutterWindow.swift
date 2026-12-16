import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var statusItem: NSStatusItem?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerDockChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerStatusBarChannel(messenger: flutterViewController.engine.binaryMessenger)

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

  /// Menu bar item showing the elapsed session time while punched in.
  private func registerStatusBarChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "clockin/statusbar", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      switch call.method {
      case "create":
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem?.button?.font = NSFont.monospacedDigitSystemFont(ofSize: 0, weight: .regular)
        self.statusItem?.isVisible = false
        result(nil)
      case "update":
        if let title = (call.arguments as? [String: Any])?["title"] as? String {
          self.statusItem?.button?.title = title
          self.statusItem?.isVisible = true
        }
        result(nil)
      case "hide":
        self.statusItem?.isVisible = false
        result(nil)
      case "remove":
        if let item = self.statusItem {
          NSStatusBar.system.removeStatusItem(item)
          self.statusItem = nil
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
