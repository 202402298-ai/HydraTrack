import 'package:audioplayers/audioplayers.dart';

AudioPlayer? _player;

void playWaterDropSound() {
  try {
    _player?.dispose();
    _player = AudioPlayer();
    _player!.play(AssetSource('sounds/water_drop.wav')).then((_) {
      Future.delayed(const Duration(milliseconds: 500), () {
        _player?.dispose();
        _player = null;
      });
    }).catchError((e) {
      _player?.dispose();
      _player = null;
    });
  } catch (_) {}
}
