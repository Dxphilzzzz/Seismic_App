import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// The looping earthquake alarm (assets/audio/alarm.mp3, the same sound as the
/// node's dashboard). It uses the phone's ALARM volume, so it also sounds when
/// the ringer is silent. There is no mute (user, 2026-12-18).
class AlarmSound {
  AudioPlayer? _player;
  bool _wanted = false;

  Future<void> play() async {
    _wanted = true;
    try {
      final player = _player ??= AudioPlayer();
      await player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            stayAwake: true,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.alarm,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
        ),
      );
      await player.setReleaseMode(ReleaseMode.loop);
      if (!_wanted) return; // closed while the player was being prepared
      await player.play(AssetSource('audio/alarm.mp3'), volume: 1);
      if (!_wanted) await player.stop();
    } catch (error) {
      debugPrint('Alarm sound failed: $error');
    }
  }

  Future<void> stop() async {
    _wanted = false;
    try {
      await _player?.stop();
    } catch (error) {
      debugPrint('Alarm sound did not stop: $error');
    }
  }

  void dispose() {
    _wanted = false;
    _player?.dispose();
  }
}
