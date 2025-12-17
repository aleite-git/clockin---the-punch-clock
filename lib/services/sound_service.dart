import 'package:audioplayers/audioplayers.dart';

/// Service to play sounds and manage mute state.
class SoundService {
  final AudioPlayer _player1 = AudioPlayer();
  final AudioPlayer _player2 = AudioPlayer();
  bool _muted = false;
  bool _initialized = false;

  bool get isMuted => _muted;

  /// Initialize the audio players by preloading the sounds.
  Future<void> init() async {
    await _player1.setSource(AssetSource('frog.aiff'));
    await _player2.setSource(AssetSource('pop.aiff'));
    _initialized = true;
  }

  /// Plays Frog then Pop sound if not muted.
  Future<void> playDing() async {
    if (_muted) return;
    if (!_initialized) {
      await init();
    }
    await _player1.stop();
    await _player2.stop();
    await _player1.play(AssetSource('frog.aiff'));
    await Future.delayed(const Duration(milliseconds: 300));
    await _player2.play(AssetSource('pop.aiff'));
  }

  /// Toggles mute state.
  void toggleMute() {
    _muted = !_muted;
  }

  /// Sets mute state.
  void setMuted(bool muted) {
    _muted = muted;
  }

  void dispose() {
    _player1.dispose();
    _player2.dispose();
  }
}
