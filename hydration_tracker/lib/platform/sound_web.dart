import 'package:web/web.dart' as web;

void playWaterDropSound() {
  final audio = web.HTMLAudioElement()
    ..src = 'assets/sounds/water_drop.wav';
  audio.play();
}
