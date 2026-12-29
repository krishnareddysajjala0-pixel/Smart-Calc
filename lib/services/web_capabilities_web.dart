import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('SmartCalcWeb')
external JSObject? get _smartCalcWeb;

/// Browser bridge calling `window.SmartCalcWeb` in `web/index.html`.
class WebCapabilities {
  WebCapabilities._();

  static void playClick() {
    _smartCalcWeb?.callMethod('playClick'.toJS);
  }

  static bool openUrl(String url) {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final res = api.callMethod<JSBoolean?>('openUrl'.toJS, url.toJS);
    return res?.toDart ?? false;
  }

  static bool downloadText(String filename, String text) {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final res = api.callMethod<JSBoolean?>(
      'downloadText'.toJS,
      filename.toJS,
      text.toJS,
    );
    return res?.toDart ?? false;
  }

  static Future<String> shareToWhatsApp(String title, String text) async {
    final api = _smartCalcWeb;
    if (api == null) return 'error';
    try {
      final promise = api.callMethod<JSPromise<JSString>>(
        'shareToWhatsApp'.toJS,
        title.toJS,
        text.toJS,
      );
      final res = await promise.toDart;
      return res.toDart;
    } catch (_) {
      return 'error';
    }
  }

  static Future<String> shareFileBytes({
    required String filename,
    required String mimeType,
    required Uint8List bytes,
    String title = '',
    String text = '',
  }) async {
    final api = _smartCalcWeb;
    if (api == null) return 'error';
    try {
      final promise = api.callMethodVarArgs<JSPromise<JSString>>(
        'shareFileBytes'.toJS,
        [
          filename.toJS,
          mimeType.toJS,
          bytes.toJS,
          title.toJS,
          text.toJS,
        ],
      );
      final res = await promise.toDart;
      return res.toDart;
    } catch (_) {
      return 'error';
    }
  }

  static bool isSpeechSupported() {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final res = api.callMethod<JSBoolean?>('isSpeechSupported'.toJS);
    return res?.toDart ?? false;
  }

  static bool startSpeech({
    String? localeId,
    required void Function(String state) onState,
    required void Function(String partial) onPartial,
    required void Function(List<String> candidates) onResult,
    required void Function(String code, String message) onError,
  }) {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final jsOnState = ((JSString st) => onState(st.toDart)).toJS;
    final jsOnPartial = ((JSString p) => onPartial(p.toDart)).toJS;
    final jsOnResult = ((JSString jsonArr) {
      try {
        final decoded = (jsonDecode(jsonArr.toDart) as List)
            .map((e) => e.toString())
            .toList();
        onResult(decoded);
      } catch (_) {
        onResult(const []);
      }
    }).toJS;
    final jsOnError =
        ((JSString code, JSString msg) => onError(code.toDart, msg.toDart))
            .toJS;

    final res = api.callMethodVarArgs<JSBoolean?>(
      'startSpeech'.toJS,
      [
        (localeId ?? '').toJS,
        jsOnState,
        jsOnPartial,
        jsOnResult,
        jsOnError,
      ],
    );
    return res?.toDart ?? false;
  }

  static void stopSpeech() {
    _smartCalcWeb?.callMethod('stopSpeech'.toJS);
  }

  static void cancelSpeech() {
    _smartCalcWeb?.callMethod('cancelSpeech'.toJS);
  }

  static bool isAudioRecordingSupported() {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final res = api.callMethod<JSBoolean?>('isAudioRecordingSupported'.toJS);
    return res?.toDart ?? false;
  }

  static Future<Map<String, dynamic>> startRecording() async {
    final api = _smartCalcWeb;
    if (api == null) {
      return {'ok': false, 'code': 'unavailable', 'message': 'Web bridge unavailable.'};
    }
    try {
      final promise = api.callMethod<JSPromise<JSString>>('startRecording'.toJS);
      final raw = await promise.toDart;
      return (jsonDecode(raw.toDart) as Map).cast<String, dynamic>();
    } catch (e) {
      return {'ok': false, 'code': 'recorder_error', 'message': '$e'};
    }
  }

  static Future<Map<String, dynamic>> stopRecording() async {
    final api = _smartCalcWeb;
    if (api == null) {
      return {'ok': false, 'code': 'unavailable', 'message': 'Web bridge unavailable.'};
    }
    try {
      final promise = api.callMethod<JSPromise<JSString>>('stopRecording'.toJS);
      final raw = await promise.toDart;
      return (jsonDecode(raw.toDart) as Map).cast<String, dynamic>();
    } catch (e) {
      return {'ok': false, 'code': 'recorder_error', 'message': '$e'};
    }
  }

  static void cancelRecording() {
    _smartCalcWeb?.callMethod('cancelRecording'.toJS);
  }

  static bool playAudio(
    String src, {
    required void Function(int positionMs, int durationMs) onPosition,
    required void Function() onEnded,
    required void Function(String error) onError,
  }) {
    final api = _smartCalcWeb;
    if (api == null) return false;
    final jsPos = ((JSNumber pos, JSNumber dur) =>
            onPosition(pos.toDartInt, dur.toDartInt))
        .toJS;
    final jsEnd = (() => onEnded()).toJS;
    final jsErr = ((JSString msg) => onError(msg.toDart)).toJS;
    final res = api.callMethodVarArgs<JSBoolean?>(
      'playAudio'.toJS,
      [src.toJS, jsPos, jsEnd, jsErr],
    );
    return res?.toDart ?? false;
  }

  static void stopAudio() {
    _smartCalcWeb?.callMethod('stopAudio'.toJS);
  }
}
