import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/presence_check.dart';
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
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late _FakeDockService dock;
  late PunchClockController punch;
  late PresenceCheck check;

  Future<void> startAt(DateTime time) async {
    now = time;
    check = PresenceCheck(
      punchController: punch,
      dockService: dock,
      clock: () => now,
    )..start();
  }

  void advance(Duration d) {
    now = now.add(d);
    check.check();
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
    check.dispose();
    punch.dispose();
  });

  test('pauses the clock after 3h straight and bounces every 10 min', () async {
    await startAt(DateTime(2026, 11, 25, 9));
    punch.punchIn();

    advance(const Duration(hours: 2, minutes: 59));
    expect(punch.state.punchedIn, isTrue);
    expect(dock.bounces, 0);

    advance(const Duration(minutes: 1)); // 3h straight
    expect(punch.state.punchedIn, isFalse); // paused
    expect(dock.bounces, 1);

    advance(const Duration(minutes: 10));
    expect(dock.bounces, 2);
    advance(const Duration(minutes: 10));
    expect(dock.bounces, 3);
  });

  test('acknowledging within 1h resumes the clock and stops bouncing', () async {
    await startAt(DateTime(2026, 11, 25, 9));
    punch.punchIn();
    advance(const Duration(hours: 3));
    expect(punch.state.punchedIn, isFalse);
    expect(dock.bounces, 1);

    advance(const Duration(minutes: 20)); // bounces again at the 10-min mark
    expect(dock.bounces, 2);
    check.acknowledge(); // user clicked the app
    expect(punch.state.punchedIn, isTrue);

    advance(const Duration(minutes: 30));
    expect(dock.bounces, 2); // no more bounces
  });

  test('after 1h without acknowledgment it stops bouncing and stays stopped', () async {
    await startAt(DateTime(2026, 11, 25, 9));
    punch.punchIn();
    advance(const Duration(hours: 3));
    expect(dock.bounces, 1);

    // Bounce every 10 min while the check is active (check runs every 30s).
    for (var i = 0; i < 5; i++) {
      advance(const Duration(minutes: 10)); // 10..50 min into the check
    }
    expect(dock.bounces, 6); // bounced at 0,10,20,30,40,50 min

    advance(const Duration(minutes: 10)); // 1h reached
    expect(punch.state.punchedIn, isFalse);
    final bouncesAtEnd = dock.bounces;

    advance(const Duration(minutes: 30)); // well past the window
    expect(dock.bounces, bouncesAtEnd); // no more bounces
    expect(punch.state.punchedIn, isFalse); // clock stays stopped
  });

  test('a manual punch-out before 3h never triggers the check', () async {
    await startAt(DateTime(2026, 11, 25, 9));
    punch.punchIn();
    advance(const Duration(hours: 2));
    punch.punchOut();
    advance(const Duration(hours: 2));
    expect(dock.bounces, 0);
  });
}
