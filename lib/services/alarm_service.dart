import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Beeps repeatedly until the user clicks on the app.
class AlarmService {
  final AudioPlayer _player;
  AppLifecycleListener? _lifecycleListener;
  bool _active = false;

  AlarmService({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  /// Preloads the beep and starts watching for clicks. Call once before use.
  Future<void> init() async {
    // The file ends in silence, so looping it gives evenly spaced beeps.
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.setSource(AssetSource('beep.wav'));

    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
    // macOS can use the first click on a background window only to activate
    // the app, without passing it on as a pointer event.
    _lifecycleListener = AppLifecycleListener(onResume: stop);
  }

  /// Starts beeping.
  Future<void> start() async {
    _active = true;
    await _player.resume();
    // Dismissed while playback was still starting.
    if (!_active) await _player.stop();
  }

  /// Stops beeping. Does nothing when not beeping.
  void stop() {
    if (!_active) return;
    _active = false;
    unawaited(_player.stop());
  }

  void _onPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent) stop();
  }

  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointerEvent);
    _lifecycleListener?.dispose();
    unawaited(_player.dispose());
  }
}
