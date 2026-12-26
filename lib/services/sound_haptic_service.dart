import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import 'web_capabilities.dart';

class SoundHapticService {
  static const MethodChannel _channel =
      MethodChannel('com.krish.calc/platform');

  static Future<void> triggerKeyFeedback(AppSettings settings) async {
    if (settings.vibrateOnTouch) {
      HapticFeedback.lightImpact();
    }
    if (settings.playSoundOnTouch) {
      if (kIsWeb) {
        WebCapabilities.playClick();
        return;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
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
    if (kIsWeb) {
      return WebCapabilities.openUrl(url);
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  /// Triggers a text file download in web browsers.
  static bool downloadTextFile(String filename, String text) {
    if (!kIsWeb) return false;
    return WebCapabilities.downloadText(filename, text);
  }

  /// Shares a note file directly to WhatsApp on Android or via Web Share / WhatsApp Web.
  /// Returns `'whatsapp'`, `'cancelled'`, `'not_installed'`, or `'error'`.
  static Future<String> shareFileToWhatsApp({
    required String title,
    required String text,
    List<String> audioPaths = const [],
  }) async {
    if (kIsWeb) {
      return WebCapabilities.shareToWhatsApp(title, text);
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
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
