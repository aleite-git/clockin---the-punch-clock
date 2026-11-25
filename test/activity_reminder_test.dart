import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/activity_reminder.dart';
import 'package:clockin/controllers/punch_clock_controller.dart';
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
  late ActivityReminder reminder;

  Future<void> startAt(DateTime time) async {
    now = time;
    reminder = ActivityReminder(
      punchController: punch,
      dockService: dock,
      clock: () => now,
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

  test('punched out: bounces after 45 min, then every 45 min', () async {
    await startAt(DateTime(2026, 11, 25, 10));

    advance(const Duration(minutes: 44));
    expect(dock.bounces, 0);
    advance(const Duration(minutes: 1));
    expect(dock.bounces, 1);
    advance(const Duration(minutes: 30));
    expect(dock.bounces, 1);
    advance(const Duration(minutes: 15));
    expect(dock.bounces, 2);
  });

  test('changing state restarts the 45 min count', () async {
    await startAt(DateTime(2026, 11, 25, 10));
    advance(const Duration(minutes: 40));

    punch.toggle(); // Punch in.
    advance(const Duration(minutes: 40));
    expect(dock.bounces, 0);
    advance(const Duration(minutes: 5));
    expect(dock.bounces, 1);
  });

  test('silent before 9:00 and from 19:00', () async {
    await startAt(DateTime(2026, 11, 25, 7));
    advance(const Duration(minutes: 90)); // 8:30.
    expect(dock.bounces, 0);
    advance(const Duration(minutes: 30)); // 9:00.
    expect(dock.bounces, 1);

    reminder.dispose();
    await startAt(DateTime(2026, 11, 25, 18));
    final before = dock.bounces;
    advance(const Duration(minutes: 60)); // 19:00.
    expect(dock.bounces, before);
  });
}
