# ClockIn

ClockIn is a simple personal punch clock built with Flutter. It helps you
track work sessions by punching in and out, then shows your daily totals.

Main goal is to track own time on projects. May be useful to others.

## Privacy 

No external calls. All data stays on your local machine.

## What it does

- Tracks time from the moment you punch in (click the punch clock).
- Saves each session as a time entry when you punch out.
- Shows today's entries, today's total, and daily totals for past 5 days.
- Plays a short sound when you punch in or out (can be muted).
- Beeps when the pomodoro timer ends until you click on the app (can be muted).
- Remembers your state if you close the app and reopen it later.

## How to use the app

1. Click the big green circle to punch in (start a session).
2. Work while the timer runs.
3. Click the big red circle to punch out (end the session).
4. Look at the left panel to see:
   - Each session duration for today.
   - Your total time for today.
   - Recent daily totals (last few days with data).
5. Use "Reset" if you want to clear all saved data and start fresh.
6. Use "Silence" to mute the punch and timer sounds (toggle it back to unmute).

## Data and storage

- Data is saved locally using SharedPreferences.
- If you were punched in when the app closed, it will resume timing when you
  open the app again.
- Entries are stored per day. When a new day starts, the list for "Today"
  resets automatically.

## Run it locally (beginner friendly)

1. Install Flutter: https://docs.flutter.dev/get-started/install
2. Open a terminal in this project folder.
3. Fetch dependencies:

```bash
flutter pub get
```

4. Run the app (macOS example):

```bash
flutter run -d macos
```

If you want to run on another device, list available devices first:

```bash
flutter devices
```

Then replace `macos` with the device ID you want to use.

## Build a release app (optional)

```bash
flutter build macos
```

The built app will appear in `build/macos/Build/Products/Release/`.

by aleite & Claude & Codex

Art: Nano Banana Pro
