import 'package:audioplayers/audioplayers.dart';

class AudioService {
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> playSiren() async {
    try {
      print("AUDIO SERVICE: [SIREN PLAYED]");
      // Uncomment and use if you have an asset
      // await _player.play(AssetSource('buzzer.mp3'));
    } catch (e) {
      print("Audio file missing: $e");
    }
  }

  static Future<void> stopSiren() async {
    try {
      await _player.stop();
    } catch (e) {
      print("Failed to stop siren: $e");
    }
  }
}
