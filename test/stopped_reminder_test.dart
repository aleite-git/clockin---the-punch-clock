import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/controllers/stopped_reminder.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/dock_service.dart';
import 'package:clockin/services/sound_service.dart';
import 'package:clockin/services/status_bar_updater.dart';

class _FakeDockService implements DockService {
  int bounces = 0;

  @override
  Future<void> requestAttention() async => bounces++;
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
  late DateTime now;
  late _FakeDockService dock;
  late PunchClockController punch;
  late StoppedReminder reminder;
  late List<bool> alerts;

  Future<void> startAt(DateTime time) async {
    now = time;
    alerts = [];
    reminder = StoppedReminder(
      punchController: punch,
      dockService: dock,
      clock: () => now,
      onStoppedOverHour: alerts.add,
    )..start();
  }

  void advance(Duration d) {
    now = now.add(d);
    reminder.check();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dock = _FakeDockService();
    punch = PunchClockController(
      repository: PunchClockRepository(),
      statusBarUpdater: NoOpStatusBarUpdater(),
      soundService: _FakeSoundService(),
    );
    await punch.initialize();
  });

  tearDown(() {
    reminder.dispose();
    punch.dispose();
  });

  test('punched out: alerts and bounces after 1h, re-bounces hourly', () async {
    await startAt(DateTime(2026, 11, 25, 10));

    advance(const Duration(minutes: 59));
    expect(alerts, isEmpty);
    expect(dock.bounces, 0);
    advance(const Duration(minutes: 1)); // 1h stopped
    expect(alerts, [true]);
    expect(dock.bounces, 1);
    advance(const Duration(minutes: 30));
    expect(dock.bounces, 1); // no extra bounce yet
    advance(const Duration(minutes: 30)); // 2h stopped
    expect(dock.bounces, 2);
  });

  test('punching in clears the alert; punching out restarts the count', () async {
    await startAt(DateTime(2026, 11, 25, 10));
    advance(const Duration(hours: 1, minutes: 1));
    expect(alerts, [true]);

    punch.toggle(); // Punch in.
    // The alert clears immediately on punch-in, without waiting for check().
    expect(alerts, [true, false]);
    expect(dock.bounces, 1);

    punch.toggle(); // Punch out again.
    advance(const Duration(minutes: 30));
    expect(alerts, [true, false]); // still under 1h since punch-out
    advance(const Duration(minutes: 31)); // over 1h again
    expect(alerts, [true, false, true]);
    expect(dock.bounces, 2);
  });

  test('punched in: never alerts', () async {
    await startAt(DateTime(2026, 11, 25, 10));
    punch.toggle(); // Punch in.
    advance(const Duration(hours: 3));
    expect(alerts, isEmpty);
    expect(dock.bounces, 0);
  });
}
