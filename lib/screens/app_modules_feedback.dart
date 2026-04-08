part of 'app_modules.dart';

class FeedbackFX {
  static final AudioPlayer _player = AudioPlayer();

  static Future<void> success() async {
    try {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
    } catch (_) {}
    try {
      if (await Vibration.hasVibrator()) {
        Vibration.vibrate(pattern: [0, 60, 40, 60]);
      }
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
  }

  static Future<void> fail() async {
    try {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
    try {
      if (await Vibration.hasVibrator()) {
        Vibration.vibrate(pattern: [0, 180, 60, 120]);
      }
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}
  }
}
