import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class FloatingWidgetServiceBridge {
  static const MethodChannel _channel =
      MethodChannel('com.krish.krishcalc/floating');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasOverlayPermission() async {
    if (!isAndroidNative) return true;
    try {
      final res = await _channel.invokeMethod<bool>('hasOverlayPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestOverlayPermission() async {
    if (!isAndroidNative) return;
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  static Future<bool> showSystemFloatingWidget({
    required double opacity,
    required String currentText,
  }) async {
    if (!isAndroidNative) return false;
    try {
      final res = await _channel.invokeMethod<bool>('showFloatingWidget', {
        'opacity': opacity,
        'text': currentText,
      });
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> hideSystemFloatingWidget() async {
    if (!isAndroidNative) return;
    try {
      await _channel.invokeMethod('hideFloatingWidget');
    } catch (_) {}
  }

  static Future<void> syncNoteText(String text) async {
    if (!isAndroidNative) return;
    try {
      await _channel.invokeMethod('syncNoteText', {'text': text});
    } catch (_) {}
  }

  static Future<String?> readFloatingNoteText() async {
    if (!isAndroidNative) return null;
    try {
      return await _channel.invokeMethod<String>('readNoteText');
    } catch (_) {
      return null;
    }
  }

  static Future<void> setKeepScreenOn(bool on) async {
    // Handled via wakelock_plus in AppController as well.
  }
}
