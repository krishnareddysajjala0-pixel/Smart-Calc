import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';

class SoundHapticService {
  static const MethodChannel _channel =
      MethodChannel('com.krish.calc/platform');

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

  /// Opens an external HTTP(S) URL in the platform browser.
  static Future<bool> openExternalUrl(String url) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  /// Shares a note file (.txt + optional audio files) directly to WhatsApp on Android.
  /// Returns `'whatsapp'`, `'not_installed'`, or `'error'`.
  static Future<String> shareFileToWhatsApp({
    required String title,
    required String text,
    List<String> audioPaths = const [],
  }) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final status = await _channel.invokeMethod<String>('shareToWhatsApp', {
          'title': title,
          'text': text,
          'audioPaths': audioPaths,
        });
        return status ?? 'error';
      } catch (_) {
        return 'error';
      }
    }
    return 'not_installed';
  }
}
