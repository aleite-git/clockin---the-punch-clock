import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'controllers/activity_reminder.dart';
import 'controllers/calendar_controller.dart';
import 'controllers/pomodoro_controller.dart';
import 'controllers/punch_clock_controller.dart';
import 'controllers/presence_check.dart';
import 'controllers/stopped_reminder.dart';
import 'repositories/manual_entry_repository.dart';
import 'repositories/pomodoro_settings_repository.dart';
import 'repositories/punch_clock_repository.dart';
import 'services/alarm_service.dart';
import 'services/dock_service.dart';
import 'services/sound_service.dart';
import 'services/status_bar_updater.dart';
import 'ui/pomodoro_timer.dart';
import 'ui/punch_clock_screen.dart';

/// Entry point for the Punch Clock app.
///
/// DEPENDENCY INJECTION:
/// We create all dependencies here and inject them down the widget tree.
/// This makes testing easier and allows swapping implementations.
///
/// V2 STATUS BAR INTEGRATION:
/// To add menu bar support in v2, replace NoOpStatusBarUpdater with
/// MacOSStatusBarUpdater (see services/status_bar_updater.dart for details).
void main() async {
  // Ensure Flutter binding is initialized before using platform channels.
  WidgetsFlutterBinding.ensureInitialized();

  // Create repository for persistence.
  final repository = PunchClockRepository();

  // Create status bar updater: shows elapsed time in the macOS menu bar
  // while punched in; no-op elsewhere.
  final statusBarUpdater = defaultTargetPlatform == TargetPlatform.macOS
      ? MacOsStatusBarUpdater()
      : NoOpStatusBarUpdater();

  // Menu bar alert arbitration: pomodoro-done (orange blink) wins over
  // stopped-over-an-hour (green flash).
  var pomodoroDone = false;
  var stoppedOverHour = false;
  void pushAlert() {
    statusBarUpdater.setAlert(
      pomodoroDone
          ? StatusBarAlert.pomodoroDone
          : stoppedOverHour
              ? StatusBarAlert.stoppedLong
              : StatusBarAlert.none,
    );
  }

  // Create sound service and preload sound.
  final soundService = SoundService();
  await soundService.init();

  // Create controller with dependencies injected.
  final controller = PunchClockController(
    repository: repository,
    statusBarUpdater: statusBarUpdater,
    soundService: soundService,
  );

  // Initialize controller (loads persisted state).
  await controller.initialize();

  // Dock icon bounce for getting attention.
  final dockService = DockService();

  // Repeating beep, silenced by clicking on the app.
  final alarmService = AlarmService();
  await alarmService.init();

  // Create pomodoro timer; when done, beeps (respecting mute) and bounces the
  // Dock icon until the user clicks on the app.
  final pomodoroController = PomodoroController(
    settings: PomodoroSettingsRepository(),
    onComplete: () {
      if (!soundService.isMuted) alarmService.start();
      dockService.requestAttention();
      pomodoroDone = true;
      pushAlert();
    },
  );
  await pomodoroController.initialize();
  // Keep the menu bar item in sync with the pomodoro: show its remaining
  // time next to the main timer while running, and clear the done alert on
  // any pomodoro change (start, stop, restart) after it fired.
  void syncPomodoroToStatusBar() {
    statusBarUpdater.setPomodoro(
      pomodoroController.isRunning
          ? formatPomodoroRemaining(pomodoroController.remaining)
          : null,
    );
    if (pomodoroDone) {
      pomodoroDone = false;
      pushAlert();
    }
  }
  pomodoroController.addListener(syncPomodoroToStatusBar);
  syncPomodoroToStatusBar();

  // The pomodoro-done flash stops when the user clicks the app,
  // same as the beep.
  void clearPomodoroDoneAlert() {
    if (pomodoroDone) {
      pomodoroDone = false;
      pushAlert();
    }
  }
  GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
    if (event is PointerDownEvent) clearPomodoroDoneAlert();
  });
  AppLifecycleListener(onResume: clearPomodoroDoneAlert);

  // Create calendar (daily totals, streak, manual activity entries).
  final calendarController = CalendarController(
    punchRepository: repository,
    manualRepository: ManualEntryRepository(),
    punchController: controller,
  );
  await calendarController.initialize();

  // Bounce the Dock icon after 45 minutes punched in or out (9:00-19:00).
  ActivityReminder(
    punchController: controller,
    dockService: dockService,
  ).start();

  // Menu bar click menu: forward the actions from the native menu
  // ("Show Window" is handled natively). "Timer" is the main punch clock.
  if (statusBarUpdater is MacOsStatusBarUpdater) {
    (statusBarUpdater as MacOsStatusBarUpdater).onMenuAction = (action) {
      switch (action) {
        case 'startPomodoro':
          pomodoroController.start();
        case 'stopPomodoro':
          pomodoroController.cancel();
        case 'startTimer':
          controller.punchIn();
        case 'stopTimer':
          controller.punchOut();
      }
    };
  }

  // Flash the menu bar green and bounce the Dock icon when the clock has
  // been stopped for more than an hour.
  StoppedReminder(
    punchController: controller,
    dockService: dockService,
    onStoppedOverHour: (active) {
      stoppedOverHour = active;
      pushAlert();
    },
  ).start();

  // After 3h of continuous work, pause the clock and bounce the Dock icon
  // every 10 minutes to check the user is still present. Clicking the app
  // within an hour resumes the clock; otherwise it stays stopped.
  PresenceCheck(
    punchController: controller,
    dockService: dockService,
  ).start();

  runApp(ClockInApp(
    controller: controller,
    pomodoroController: pomodoroController,
    calendarController: calendarController,
  ));
}

/// Root widget for the Punch Clock application.
class ClockInApp extends StatelessWidget {
  final PunchClockController controller;
  final PomodoroController pomodoroController;
  final CalendarController calendarController;

  const ClockInApp({
    super.key,
    required this.controller,
    required this.pomodoroController,
    required this.calendarController,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clock In',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Use Cupertino-style theme for macOS native feel.
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF007AFF), // macOS blue
          brightness: Brightness.light,
        ),
        fontFamily: '.SF Pro Text', // macOS system font
        useMaterial3: true,
      ),
      home: PunchClockScreen(
        controller: controller,
        pomodoroController: pomodoroController,
        calendarController: calendarController,
      ),
    );
  }
}
