import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/calendar_controller.dart';
import 'package:clockin/controllers/pomodoro_controller.dart';
import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/models/punch_clock_state.dart';
import 'package:clockin/repositories/manual_entry_repository.dart';
import 'package:clockin/repositories/pomodoro_settings_repository.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/sound_service.dart';
import 'package:clockin/services/status_bar_updater.dart';
import 'package:clockin/ui/punch_clock_screen.dart';

/// Mock repository for testing that doesn't use SharedPreferences.
class MockPunchClockRepository extends PunchClockRepository {
  PunchClockState _state = PunchClockState.initial();

  @override
  Future<void> init() async {
    // Real init over the mocked SharedPreferences (set in setUp).
    await super.init();
  }

  @override
  Future<PunchClockState> load() async {
    return _state;
  }

  @override
  Future<void> save(PunchClockState state) async {
    _state = state;
  }

  @override
  Future<void> clear() async {
    _state = PunchClockState.initial();
  }
}

/// Silent stand-in so tests don't create real audio players.
class _FakeSoundService implements SoundService {
  @override
  bool get isMuted => true;
  @override
  Future<void> init() async {}
  @override
  Future<void> playDing() async {}
  @override
  void toggleMute() {}
  @override
  void setMuted(bool muted) {}
  @override
  void dispose() {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  /// Builds the screen with all required controllers wired up.
  Future<(
    PunchClockController,
    PomodoroController,
    CalendarController,
  )> buildControllers() async {
    final repository = MockPunchClockRepository();
    final controller = PunchClockController(
      repository: repository,
      statusBarUpdater: NoOpStatusBarUpdater(),
      soundService: _FakeSoundService(),
    );
    await controller.initialize();

    final pomodoro = PomodoroController(
      settings: PomodoroSettingsRepository(),
    );
    await pomodoro.initialize();

    final calendar = CalendarController(
      punchRepository: repository,
      manualRepository: ManualEntryRepository(),
      punchController: controller,
    );
    await calendar.initialize();

    return (controller, pomodoro, calendar);
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    PunchClockController controller,
    PomodoroController pomodoro,
    CalendarController calendar,
  ) async {
    // The macOS layout needs more width than the default 800x600 test surface.
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      MaterialApp(
        home: PunchClockScreen(
          controller: controller,
          pomodoroController: pomodoro,
          calendarController: calendar,
        ),
      ),
    );
  }

  /// The big circular logo button toggles punch in/out.
  Finder logoButton() => find.byWidgetPredicate(
    (w) => w is Image && (w.image as AssetImage).assetName == 'assets/logo.png',
  );

  testWidgets('Punch clock shows initial state', (WidgetTester tester) async {
    final (controller, pomodoro, calendar) = await buildControllers();
    await pumpScreen(tester, controller, pomodoro, calendar);

    expect(find.text('ELAPSED TIME'), findsOneWidget);
    expect(find.text('00:00:00'), findsWidgets);
    expect(find.text('Reset'), findsOneWidget);

    controller.dispose();
    pomodoro.dispose();
    calendar.dispose();
  });

  testWidgets('Logo button toggles punch state', (WidgetTester tester) async {
    final (controller, pomodoro, calendar) = await buildControllers();
    await pumpScreen(tester, controller, pomodoro, calendar);

    await tester.tap(logoButton());
    await tester.pump();
    expect(controller.state.punchedIn, isTrue);

    await tester.tap(logoButton());
    await tester.pump();
    expect(controller.state.punchedIn, isFalse);

    controller.dispose();
    pomodoro.dispose();
    calendar.dispose();
  });

  testWidgets('Reset returns to initial state', (WidgetTester tester) async {
    final (controller, pomodoro, calendar) = await buildControllers();
    await pumpScreen(tester, controller, pomodoro, calendar);

    // Punch in first.
    await tester.tap(logoButton());
    await tester.pump();
    expect(controller.state.punchedIn, isTrue);

    // Tap Reset.
    await tester.tap(find.text('Reset'));
    await tester.pump();

    expect(controller.state.punchedIn, isFalse);
    expect(find.text('ELAPSED TIME'), findsOneWidget);

    controller.dispose();
    pomodoro.dispose();
    calendar.dispose();
  });
}
