import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:clockin/controllers/punch_clock_controller.dart';
import 'package:clockin/repositories/punch_clock_repository.dart';
import 'package:clockin/services/sound_service.dart';
import 'package:clockin/services/status_bar_updater.dart';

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
  late PunchClockController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = PunchClockController(
      repository: PunchClockRepository(),
      statusBarUpdater: NoOpStatusBarUpdater(),
      soundService: _FakeSoundService(),
    );
    await controller.initialize();
  });

  tearDown(() => controller.dispose());

  test('punchIn punches in and is idempotent', () {
    controller.punchIn();
    expect(controller.state.punchedIn, isTrue);
    final start = controller.state.startTime;
    controller.punchIn(); // No-op while already punched in.
    expect(controller.state.punchedIn, isTrue);
    expect(controller.state.startTime, start);
  });

  test('punchOut punches out and is idempotent', () {
    controller.punchOut(); // No-op while already punched out.
    expect(controller.state.punchedIn, isFalse);

    controller.punchIn();
    controller.punchOut();
    expect(controller.state.punchedIn, isFalse);
    expect(controller.state.startTime, isNull);
  });

  test('toggle still switches between the two states', () {
    controller.toggle();
    expect(controller.state.punchedIn, isTrue);
    controller.toggle();
    expect(controller.state.punchedIn, isFalse);
  });
}
