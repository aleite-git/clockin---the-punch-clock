import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/models/punch_clock_state.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/status_bar_updater.dart';
import 'package:clockin/ui/punch_clock_screen.dart';

/// Mock repository for testing that doesn't use SharedPreferences.
class MockPunchClockRepository extends PunchClockRepository {
  PunchClockState _state = PunchClockState.initial();

  @override
  Future<void> init() async {
    // No-op for testing.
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

void main() {
  testWidgets('Punch clock shows initial state', (WidgetTester tester) async {
    // Create mock dependencies.
    final repository = MockPunchClockRepository();
    final statusBarUpdater = NoOpStatusBarUpdater();
    final controller = PunchClockController(
      repository: repository,
      statusBarUpdater: statusBarUpdater,
    );

    // Initialize controller.
    await controller.initialize();

    // Build our app and trigger a frame.
    await tester.pumpWidget(
      MaterialApp(
        home: PunchClockScreen(controller: controller),
      ),
    );

    // Verify initial state.
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('Punch In'), findsOneWidget);
    expect(find.text('Status: Off'), findsOneWidget);

    // Clean up: dispose controller to cancel any timers.
    controller.dispose();
  });

  testWidgets('Punch In button toggles to Punch Out', (WidgetTester tester) async {
    final repository = MockPunchClockRepository();
    final statusBarUpdater = NoOpStatusBarUpdater();
    final controller = PunchClockController(
      repository: repository,
      statusBarUpdater: statusBarUpdater,
    );

    await controller.initialize();

    await tester.pumpWidget(
      MaterialApp(
        home: PunchClockScreen(controller: controller),
      ),
    );

    // Tap Punch In button.
    await tester.tap(find.text('Punch In'));
    await tester.pump();

    // Verify state changed.
    expect(find.text('Punch Out'), findsOneWidget);
    expect(find.text('Status: Working'), findsOneWidget);

    // Clean up: dispose controller to cancel any timers.
    controller.dispose();
  });

  testWidgets('Reset returns to initial state', (WidgetTester tester) async {
    final repository = MockPunchClockRepository();
    final statusBarUpdater = NoOpStatusBarUpdater();
    final controller = PunchClockController(
      repository: repository,
      statusBarUpdater: statusBarUpdater,
    );

    await controller.initialize();

    await tester.pumpWidget(
      MaterialApp(
        home: PunchClockScreen(controller: controller),
      ),
    );

    // Punch in first.
    await tester.tap(find.text('Punch In'));
    await tester.pump();

    // Tap Reset.
    await tester.tap(find.text('Reset'));
    await tester.pump();

    // Verify reset to initial state.
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('Punch In'), findsOneWidget);
    expect(find.text('Status: Off'), findsOneWidget);

    // Clean up: dispose controller to cancel any timers.
    controller.dispose();
  });
}
