import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clockin/services/alarm_service.dart';

/// Records playback without touching real audio.
class _FakePlayer implements AudioPlayer {
  bool playing = false;
  ReleaseMode? lastReleaseMode;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async =>
      lastReleaseMode = releaseMode;
  @override
  Future<void> setSource(Source source) async {}
  @override
  Future<void> resume() async => playing = true;
  @override
  Future<void> stop() async => playing = false;
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('beeps on a loop until the app is clicked', (tester) async {
    final player = _FakePlayer();
    final alarm = AlarmService(player: player);
    await alarm.init();
    await tester.pumpWidget(const SizedBox.expand());

    await alarm.start();
    await tester.pump(const Duration(minutes: 5));
    expect(player.lastReleaseMode, ReleaseMode.loop);
    expect(player.playing, isTrue);

    await tester.tapAt(const Offset(10, 10));
    expect(player.playing, isFalse);
    alarm.dispose();
  });

  testWidgets('stops when the app is brought to the front', (tester) async {
    final player = _FakePlayer();
    final alarm = AlarmService(player: player);
    await alarm.init();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);

    await alarm.start();
    expect(player.playing, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(player.playing, isFalse);
    alarm.dispose();
  });
}
