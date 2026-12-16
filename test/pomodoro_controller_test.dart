import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/pomodoro_controller.dart';
import 'package:clockin/repositories/pomodoro_settings_repository.dart';

void main() {
  late DateTime now;
  late int completions;
  late PomodoroController controller;

  PomodoroController createController() => PomodoroController(
    settings: PomodoroSettingsRepository(),
    clock: () => now,
    onComplete: () => completions++,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 1, 1, 9);
    completions = 0;
    controller = createController();
    await controller.initialize();
  });

  tearDown(() => controller.dispose());

  test('defaults to 20 minutes and idle', () {
    expect(controller.minutes, 20);
    expect(controller.remaining, const Duration(minutes: 20));
    expect(controller.isRunning, isFalse);
  });

  test('minutes setting persists across instances', () async {
    controller.setMinutes(35);
    await Future<void>.delayed(Duration.zero);

    final reloaded = createController();
    await reloaded.initialize();
    expect(reloaded.minutes, 35);
    expect(reloaded.remaining, const Duration(minutes: 35));
    reloaded.dispose();
  });

  test('setMinutes clamps and is ignored while running', () {
    controller.setMinutes(0);
    expect(controller.minutes, 1);
    controller.setMinutes(5);
    controller.start();
    controller.setMinutes(10);
    expect(controller.minutes, 5);
  });

  test('counts down from end time and completes once', () {
    controller.setMinutes(1);
    controller.start();

    now = now.add(const Duration(seconds: 45));
    controller.tick();
    expect(controller.remaining, const Duration(seconds: 15));
    expect(controller.progress, closeTo(0.75, 0.001));

    now = now.add(const Duration(seconds: 20));
    controller.tick();
    controller.tick();
    expect(controller.isRunning, isFalse);
    expect(controller.remaining, const Duration(minutes: 1));
    expect(completions, 1);
  });

  test('cancel stops without completing', () {
    controller.start();
    controller.toggle();
    expect(controller.isRunning, isFalse);
    expect(completions, 0);
  });

  test('restart starts a fresh full countdown while running', () {
    controller.setMinutes(5);
    controller.start();

    now = now.add(const Duration(minutes: 2));
    controller.tick();
    expect(controller.remaining, const Duration(minutes: 3));

    controller.restart();
    expect(controller.isRunning, isTrue);
    expect(controller.remaining, const Duration(minutes: 5));
    expect(completions, 0);

    now = now.add(const Duration(minutes: 6));
    controller.tick();
    expect(controller.isRunning, isFalse);
    expect(completions, 1);
  });

  test('restart starts the countdown when idle', () {
    controller.restart();
    expect(controller.isRunning, isTrue);
    expect(controller.remaining, const Duration(minutes: 20));
  });
}
