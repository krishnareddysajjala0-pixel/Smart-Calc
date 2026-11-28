import 'package:flutter/services.dart';
import '../models/app_settings.dart';

class SoundHapticService {
  static const MethodChannel _channel =
      MethodChannel('com.krish.krishcalc/platform');

  static Future<void> triggerKeyFeedback(AppSettings settings) async {
    if (settings.vibrateOnTouch) {
      HapticFeedback.lightImpact();
    }
    if (settings.playSoundOnTouch) {
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {}
      try {
        await _channel.invokeMethod('playClickSound');
      } catch (_) {}
    }
  }
}
