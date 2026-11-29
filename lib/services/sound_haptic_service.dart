import 'package:flutter/foundation.dart';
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
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _channel.invokeMethod('playClickSound');
          return;
        } catch (_) {}
      }
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {}
    }
  }
}
