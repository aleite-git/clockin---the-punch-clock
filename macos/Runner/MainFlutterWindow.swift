import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var statusItem: NSStatusItem?
  private var statusChannel: FlutterMethodChannel?
  private var blinkTimer: Timer?
  private var currentTitle = ""
  private var currentPomodoro = ""
  private var currentMode = "normal"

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

  /// Menu bar item showing the elapsed session time, with a click menu and
  /// alert modes (blinking fire-orange when the pomodoro ends, blinking
  /// green when the clock has been stopped for over an hour).
  private func registerStatusBarChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "clockin/statusbar", binaryMessenger: messenger)
    self.statusChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      switch call.method {
      case "create":
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.font = NSFont.monospacedDigitSystemFont(ofSize: 0, weight: .regular)
        item.menu = self.buildStatusMenu()
        item.isVisible = false
        self.statusItem = item
        result(nil)
      case "update":
        if let args = call.arguments as? [String: Any], let title = args["title"] as? String {
          self.currentTitle = title
          self.currentPomodoro = args["pomodoro"] as? String ?? ""
          self.applyTitle()
          self.statusItem?.isVisible = true
        }
        result(nil)
      case "setMode":
        if let mode = (call.arguments as? [String: Any])?["mode"] as? String {
          self.currentMode = mode
          self.applyMode()
        }
        result(nil)
      case "hide":
        self.statusItem?.isVisible = false
        result(nil)
      case "remove":
        self.stopBlink()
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

  /// Click menu shown when the status item is clicked.
  private func buildStatusMenu() -> NSMenu {
    let menu = NSMenu()
    menu.addItem(NSMenuItem(title: "Show Window", action: #selector(showMainWindow), keyEquivalent: ""))
    menu.addItem(NSMenuItem(title: "Start Pomodoro", action: #selector(didTapPomodoroStart), keyEquivalent: ""))
    menu.addItem(NSMenuItem(title: "Stop Pomodoro", action: #selector(didTapPomodoroStop), keyEquivalent: ""))
    menu.addItem(NSMenuItem(title: "Start Timer", action: #selector(didTapTimerStart), keyEquivalent: ""))
    menu.addItem(NSMenuItem(title: "Stop Timer", action: #selector(didTapTimerStop), keyEquivalent: ""))
    for item in menu.items { item.target = self }
    return menu
  }

  @objc private func showMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    self.makeKeyAndOrderFront(nil)
  }

  @objc private func didTapPomodoroStart() { statusChannel?.invokeMethod("menuAction", arguments: "startPomodoro") }
  @objc private func didTapPomodoroStop() { statusChannel?.invokeMethod("menuAction", arguments: "stopPomodoro") }
  @objc private func didTapTimerStart() { statusChannel?.invokeMethod("menuAction", arguments: "startTimer") }
  @objc private func didTapTimerStop() { statusChannel?.invokeMethod("menuAction", arguments: "stopTimer") }

  /// Applies the current alert mode: text color plus blinking.
  private func applyMode() {
    applyTitle()
    if currentMode == "normal" {
      stopBlink()
    } else {
      startBlink()
    }
  }

  /// Sets the title with the color for the current mode. In normal mode with
  /// a pomodoro running, the pomodoro countdown is appended in fire orange.
  private func applyTitle() {
    guard let button = statusItem?.button else { return }
    let font = button.font ?? NSFont.monospacedDigitSystemFont(ofSize: 0, weight: .regular)
    let modeColor: NSColor?
    switch currentMode {
    case "pomodoroDone":
      modeColor = NSColor(red: 1.0, green: 0.27, blue: 0.0, alpha: 1.0) // fire orange
    case "stoppedLong":
      modeColor = NSColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 1.0) // green
    default:
      modeColor = nil
    }

    if currentMode == "normal" && !currentPomodoro.isEmpty {
      let combined = NSMutableAttributedString(
        string: currentTitle,
        attributes: [.font: font]
      )
      combined.append(NSAttributedString(string: "  ", attributes: [.font: font]))
      combined.append(NSAttributedString(string: currentPomodoro, attributes: [
        .font: font,
        .foregroundColor: NSColor(red: 1.0, green: 0.27, blue: 0.0, alpha: 1.0), // fire orange
      ]))
      button.attributedTitle = combined
      return
    }

    var attributes: [NSAttributedString.Key: Any] = [.font: font]
    if let modeColor = modeColor {
      attributes[.foregroundColor] = modeColor
    }
    button.attributedTitle = NSAttributedString(string: currentTitle, attributes: attributes)
  }

  /// Blinks the status item text by pulsing its alpha.
  private func startBlink() {
    guard blinkTimer == nil else { return }
    blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
      guard let button = self?.statusItem?.button else { return }
      button.alphaValue = button.alphaValue < 0.5 ? 1.0 : 0.15
    }
  }

  private func stopBlink() {
    blinkTimer?.invalidate()
    blinkTimer = nil
    statusItem?.button?.alphaValue = 1.0
  }
}
