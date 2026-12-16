# Handover: Work chat → Vibe Code session (ClockIn)

## Context

ClockIn is a Flutter punch-clock app (macOS target). A Work chat was used to add a
macOS menu bar feature and to plan a build + launchd deployment. This file hands
that work over to a Vibe Code session. Read it, then delete it if you like.

## What was already changed (on disk, not yet built)

1. **`lib/services/status_bar_updater.dart`**
   - Added `MacOsStatusBarUpdater`, a real implementation of the existing
     `StatusBarUpdater` interface, using the `clockin/statusbar` platform channel.
   - Shows elapsed time (`MM:SS`, or `H:MM:SS` after an hour) as a menu bar item
     while punched in; hides it when punched out.
   - `NoOpStatusBarUpdater` still exists (tests and non-macOS platforms use it).
2. **`lib/main.dart`**
   - Injects `MacOsStatusBarUpdater()` when `defaultTargetPlatform == TargetPlatform.macOS`,
     otherwise `NoOpStatusBarUpdater()`.
   - The controller already calls `update()` on every tick, so no controller changes
     were needed.
3. **`macos/Runner/MainFlutterWindow.swift`**
   - Added a `clockin/statusbar` method channel handler and an `NSStatusItem`
     (monospaced-digit font, `isVisible` toggling).
   - Methods: `create`, `update` (sets title + shows), `hide`, `remove`.

Backups of the pre-edit versions of these three files are in `/tmp` on the
server sandbox (status_bar_updater.dart.bak, MainFlutterWindow.swift.bak,
main.dart.bak) — not on this machine.

## Open decisions already made by the user

- App should **show its main window** when launchd starts it (not menu-bar-only).
- Deploy the built app to **`/Applications`**.
- Use **launchd** (LaunchAgent at login) to start it.
- Not yet decided: whether to change `applicationShouldTerminateAfterLastWindowClosed`
  in `macos/Runner/AppDelegate.swift` from `true` to `false` so the app keeps running
  in the menu bar after the window is closed. Ask the user before changing it.

## Tasks to do in the Code session

1. **Build**: `flutter pub get && flutter build macos --release`
   (the previous Release build in `build/macos/Build/Products/Release/clockin.app`
   is from Dec 3 and does NOT include the status bar changes).
   Run `flutter test` first if convenient; the tests use `NoOpStatusBarUpdater`
   and should be unaffected.
2. **Deploy**: copy the fresh `clockin.app` to `/Applications`
   (replace any existing one there).
3. **LaunchAgent**: create `~/Library/LaunchAgents/com.al.clockin.plist` that
   runs `/Applications/clockin.app/Contents/MacOS/clockin` at login
   (`RunAtLoad = true`), then load it with
   `launchctl load ~/Library/LaunchAgents/com.al.clockin.plist` (or `bootstrap gui/$(id -u) ...`).
4. Verify the menu bar item appears after punching in, and that launchd starts
   the app at login.

## Notes

- App bundle id: check `macos/Runner/Configs/AppInfo.xcconfig` (defaults to
  `com.example.clockin` unless changed); use the matching label in the plist.
- All data is local (SharedPreferences); no network calls anywhere in the app.
