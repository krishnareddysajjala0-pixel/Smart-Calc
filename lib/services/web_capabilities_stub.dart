import 'dart:typed_data';

/// No-op non-web stubs for browser-specific features.
class WebCapabilities {
  WebCapabilities._();

  static void playClick() {}

  static bool openUrl(String url) => false;

  static bool downloadText(String filename, String text) => false;

  static Future<String> shareToWhatsApp(String title, String text) async =>
      'not_installed';

  static Future<String> shareFileBytes({
    required String filename,
    required String mimeType,
    required Uint8List bytes,
    String title = '',
    String text = '',
  }) async =>
      'unsupported';

  static bool isSpeechSupported() => false;

  static bool startSpeech({
    String? localeId,
    required void Function(String state) onState,
    required void Function(String partial) onPartial,
    required void Function(List<String> candidates) onResult,
    required void Function(String code, String message) onError,
  }) =>
      false;

  static void stopSpeech() {}

  static void cancelSpeech() {}

  static bool isAudioRecordingSupported() => false;

  static Future<Map<String, dynamic>> startRecording() async => {
        'ok': false,
        'code': 'unsupported',
        'message': 'Unsupported on this platform.',
      };

  static Future<Map<String, dynamic>> stopRecording() async => {
        'ok': false,
        'code': 'unsupported',
        'message': 'Unsupported on this platform.',
      };

  static void cancelRecording() {}

  static bool playAudio(
    String src, {
    required void Function(int positionMs, int durationMs) onPosition,
    required void Function() onEnded,
    required void Function(String error) onError,
  }) =>
      false;

  static void stopAudio() {}
}
