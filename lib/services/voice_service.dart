import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/note_models.dart';
import 'voice_number_normalizer.dart';
import 'web_capabilities.dart';

/// Formats spoken phrases into clean notepad calculator text & expressions.
class VoiceMathFormatter {
  static String selectBestSpeechTranscript(
    List<String> candidates, {
    String fallbackRaw = '',
  }) {
    if (candidates.isEmpty) return fallbackRaw;
    return VoiceNumberNormalizer.selectBestCandidate(candidates);
  }

  static const Map<String, String> _exactSymbolCommands = {
    'plus': '+',
    'add': '+',
    'minus': '-',
    'subtract': '-',
    'into': '*',
    'in to': '*',
    'multiply': '*',
    'multiply by': '*',
    'multiplied by': '*',
    'times': '*',
    'by': '/',
    'divide': '/',
    'divide by': '/',
    'divided by': '/',
    'slash': '/',
    'over': '/',
    'percent': '%',
    'per cent': '%',
    'percentage': '%',
    'comma': ',',
    'kama': ',',
    'kamma': ',',
    'caama': ',',
    'less than': '<',
    'greater than': '>',
    'less than or equal to': '<=',
    'less than equal to': '<=',
    'greater than or equal to': '>=',
    'greater than equal to': '>=',
    'equal': '=',
    'equals': '=',
    'equal to': '=',
    'equals to': '=',
    'not equal': '!=',
    'not equals': '!=',
    'not equal to': '!=',
    'point': '.',
    'dot': '.',
    'decimal': '.',
    'open bracket': '(',
    'left bracket': '(',
    'bracket open': '(',
    'open parenthesis': '(',
    'left parenthesis': '(',
    'close bracket': ')',
    'right bracket': ')',
    'bracket close': ')',
    'close parenthesis': ')',
    'right parenthesis': ')',
    'power': '^',
    'caret': '^',
    'colon': ':',
    'semicolon': ';',
    'semi colon': ';',
    'hash': '#',
    'hashtag': '#',
    'dollar': '\$',
    'rupee': '₹',
    'rupees': '₹',
    'new line': '\n',
    'next line': '\n',
  };

  static String formatSpeechToNoteText(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return '';

    final commandKey = text
        .toLowerCase()
        .replaceAll(RegExp(r'[.?!]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final exactCmd = _exactSymbolCommands[commandKey];
    if (exactCmd != null) return exactCmd;

    // Normalize native Unicode script digits and spoken number words in any
    // language before applying symbol/percent rewrites.
    text = VoiceNumberNormalizer.normalize(text);

    // Line breaks
    text = text.replaceAll(
      RegExp(r'\s*\b(?:new line|next line)\b\s*', caseSensitive: false),
      '\n',
    );

    // Parentheses / brackets
    text = text.replaceAll(
      RegExp(
          r'\b(?:(?:open|left)\s+(?:parenthesis|bracket)|(?:bracket|parenthesis)\s+open)\b\s*',
          caseSensitive: false),
      '(',
    );
    text = text.replaceAll(
      RegExp(
          r'\s*\b(?:(?:close|right)\s+(?:parenthesis|bracket)|(?:bracket|parenthesis)\s+close)\b',
          caseSensitive: false),
      ')',
    );

    // Comparison & comma operators (handles 'kama'/'comma', 'less than', 'greater than')
    text = text.replaceAll(
      RegExp(
          r'\s*\b(?:less than or equal to|less than equal to)\b\s*',
          caseSensitive: false),
      ' <= ',
    );
    text = text.replaceAll(
      RegExp(
          r'\s*\b(?:greater than or equal to|greater than equal to)\b\s*',
          caseSensitive: false),
      ' >= ',
    );
    text = text.replaceAll(
      RegExp(r'\s*\b(?:not equal to|not equals|not equal)\b\s*',
          caseSensitive: false),
      ' != ',
    );
    text = text.replaceAll(
      RegExp(r'\s*\bless than\b\s*', caseSensitive: false),
      ' < ',
    );
    text = text.replaceAll(
      RegExp(r'\s*\bgreater than\b\s*', caseSensitive: false),
      ' > ',
    );
    text = text.replaceAll(
      RegExp(r'\s*\b(?:comma|kama|kamma|caama)\b\s*', caseSensitive: false),
      ', ',
    );

    // Percentages attached to preceding number or ')'
    text = text.replaceAllMapped(
      RegExp(r'(\d|\))\s*\b(?:per\s?cent|percentage|percent)\b',
          caseSensitive: false),
      (m) => '${m.group(1)}%',
    );

    // Division: unambiguous forms + numeric context 'by' (e.g. '100 by 5')
    text = text.replaceAllMapped(
      RegExp(r'(\S)\s+\b(?:divided by|divide by|divide)\b\s*',
          caseSensitive: false),
      (m) => '${m.group(1)} / ',
    );
    text = text.replaceAllMapped(
      RegExp(
          r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\bby\b\s+(?=\d|\(|\$|#|₹|€|£|¥)',
          caseSensitive: false),
      (m) => '${m.group(1)} / ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\bby\b\s*$', caseSensitive: false),
      (m) => '${m.group(1)} /',
    );
    text = text.replaceAll(
      RegExp(r'^\s*\bby\b\s+(?=\d|\(|\$|#|₹|€|£|¥)', caseSensitive: false),
      '/ ',
    );

    // Multiplication: unambiguous forms + numeric context 'into'/'in to'/'times'
    text = text.replaceAll(
      RegExp(r'\b(?:multiplied by|multiply by|multiply)\b',
          caseSensitive: false),
      '*',
    );
    text = text.replaceAllMapped(
      RegExp(
          r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\b(?:times|into|in to)\b\s+(?=\d|\(|\$|#|₹|€|£|¥)',
          caseSensitive: false),
      (m) => '${m.group(1)} * ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\b(?:times|into|in to)\b\s*$',
          caseSensitive: false),
      (m) => '${m.group(1)} *',
    );
    text = text.replaceAll(
      RegExp(r'^\s*\b(?:times|into|in to)\b\s+(?=\d|\(|\$|#|₹|€|£|¥)',
          caseSensitive: false),
      '* ',
    );

    text = text.replaceAll(
      RegExp(r'\bplus\b', caseSensitive: false),
      '+',
    );
    text = text.replaceAllMapped(
      RegExp(
          r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\bminus\b\s+(?=\d|\(|\$|#|₹|€|£|¥)',
          caseSensitive: false),
      (m) => '${m.group(1)} - ',
    );
    text = text.replaceAll(
      RegExp(r'\bminus\b(?=\s+\d)', caseSensitive: false),
      '-',
    );
    text = text.replaceAllMapped(
      RegExp(
          r'(\d|\)|\$|#|₹|€|£|¥|%)\s+\b(?:raised to|to the power of|power)\b\s+(?=\d|\(|\$|#|₹|€|£|¥)',
          caseSensitive: false),
      (m) => '${m.group(1)} ^ ',
    );
    text = text.replaceAllMapped(
      RegExp(r'(\S)\s+\b(?:equals to|equal to|equals)\b',
          caseSensitive: false),
      (m) => '${m.group(1)} =',
    );

    // Collapse repeated spaces on each line without collapsing newlines
    final lines = text
        .split('\n')
        .map((line) => line
            .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
            .replaceAll(RegExp(r'\s+,'), ',')
            .trim())
        .toList();
    return lines.join('\n').trim();
  }
}

class VoiceOperationResult {
  final bool ok;
  final String? errorCode;
  final String? errorMessage;

  const VoiceOperationResult.success()
      : ok = true,
        errorCode = null,
        errorMessage = null;

  const VoiceOperationResult.failure(this.errorCode, this.errorMessage)
      : ok = false;

  bool get isPermanentlyDenied => errorCode == 'permission_permanently_denied';
}

class VoiceLocaleOption {
  final String localeId;
  final String shortCode;
  final String label;

  const VoiceLocaleOption({
    required this.localeId,
    required this.shortCode,
    required this.label,
  });

  static const List<VoiceLocaleOption> curated = [
    VoiceLocaleOption(localeId: '', shortCode: 'Auto', label: 'System Default'),
    VoiceLocaleOption(localeId: 'en-US', shortCode: 'EN', label: 'English (US)'),
    VoiceLocaleOption(
        localeId: 'en-IN', shortCode: 'EN-IN', label: 'English (India)'),
    VoiceLocaleOption(localeId: 'hi-IN', shortCode: 'HI', label: 'Hindi (हिन्दी)'),
    VoiceLocaleOption(localeId: 'te-IN', shortCode: 'TE', label: 'Telugu (తెలుగు)'),
    VoiceLocaleOption(localeId: 'ta-IN', shortCode: 'TA', label: 'Tamil (தமிழ்)'),
    VoiceLocaleOption(localeId: 'kn-IN', shortCode: 'KN', label: 'Kannada (ಕನ್ನಡ)'),
    VoiceLocaleOption(
        localeId: 'ml-IN', shortCode: 'ML', label: 'Malayalam (മലയാളം)'),
    VoiceLocaleOption(localeId: 'mr-IN', shortCode: 'MR', label: 'Marathi (मराठी)'),
    VoiceLocaleOption(localeId: 'bn-IN', shortCode: 'BN', label: 'Bengali (বাংলা)'),
    VoiceLocaleOption(localeId: 'es-ES', shortCode: 'ES', label: 'Spanish'),
    VoiceLocaleOption(localeId: 'fr-FR', shortCode: 'FR', label: 'French'),
    VoiceLocaleOption(localeId: 'ar-SA', shortCode: 'AR', label: 'Arabic'),
    VoiceLocaleOption(localeId: 'ja-JP', shortCode: 'JA', label: 'Japanese'),
  ];

  static VoiceLocaleOption byLocaleId(String id) {
    for (final opt in curated) {
      if (opt.localeId == id) return opt;
    }
    if (id.isNotEmpty) {
      final short = id.split(RegExp(r'[-_]')).first.toUpperCase();
      return VoiceLocaleOption(localeId: id, shortCode: short, label: id);
    }
    return curated.first;
  }
}

/// Manages Voice Typing (speech-to-text), Voice Memo recording, and audio playback.
class VoiceService extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel('com.krish.calc/voice');

  bool _isListening = false;
  bool get isListening => _isListening;

  String _listeningStage = 'idle';
  String get listeningStage => _listeningStage;

  String _partialText = '';
  String get partialText => _partialText;

  bool _isRecording = false;
  bool get isRecording => _isRecording;

  Duration _recordingElapsed = Duration.zero;
  Duration get recordingElapsed => _recordingElapsed;

  String? _playingFilePath;
  String? get playingFilePath => _playingFilePath;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  int _playbackPositionMs = 0;
  int get playbackPositionMs => _playbackPositionMs;

  int _playbackDurationMs = 0;
  int get playbackDurationMs => _playbackDurationMs;

  Timer? _recordingTimer;
  DateTime? _recordingStartedAt;

  void Function(String formattedText)? _onFinalTranscript;
  void Function(String code, String message)? _onVoiceTypingError;

  VoiceService() {
    _channel.setMethodCallHandler(_onPlatformMethod);
  }

  static bool get _supportsNativeVoice =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get formattedRecordingElapsed {
    final totalSec = _recordingElapsed.inSeconds;
    final mins = totalSec ~/ 60;
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<dynamic> _onPlatformMethod(MethodCall call) async {
    final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? const {};
    switch (call.method) {
      case 'onVoiceTypingState':
        final st = args['state'] as String? ?? 'idle';
        if (st == 'done' || st == 'idle') {
          _isListening = false;
          _listeningStage = 'idle';
          _partialText = '';
        } else {
          _isListening = true;
          _listeningStage = st;
        }
        notifyListeners();
        break;
      case 'onVoiceTypingPartial':
        final rawPartial = args['text'] as String? ?? '';
        _partialText = VoiceMathFormatter.formatSpeechToNoteText(rawPartial);
        notifyListeners();
        break;
      case 'onVoiceTypingResult':
        final raw = args['text'] as String? ?? '';
        final rawCandidates = (args['candidates'] as List?)
                ?.whereType<String>()
                .toList() ??
            const <String>[];
        final chosenRaw = rawCandidates.isNotEmpty
            ? VoiceMathFormatter.selectBestSpeechTranscript(
                rawCandidates,
                fallbackRaw: raw,
              )
            : raw;
        _isListening = false;
        _listeningStage = 'idle';
        _partialText = '';
        notifyListeners();
        final formatted = VoiceMathFormatter.formatSpeechToNoteText(chosenRaw);
        if (formatted.isNotEmpty) {
          _onFinalTranscript?.call(formatted);
        }
        break;
      case 'onVoiceTypingError':
        final code = args['code'] as String? ?? 'speech_error';
        final msg = args['message'] as String? ?? 'Voice typing failed.';
        _isListening = false;
        _listeningStage = 'idle';
        _partialText = '';
        notifyListeners();
        _onVoiceTypingError?.call(code, msg);
        break;
      case 'onPlaybackPosition':
        _playingFilePath = args['filePath'] as String?;
        _playbackPositionMs = (args['positionMs'] as num?)?.toInt() ?? 0;
        _playbackDurationMs = (args['durationMs'] as num?)?.toInt() ?? 0;
        _isPlaying = true;
        notifyListeners();
        break;
      case 'onPlaybackComplete':
        _isPlaying = false;
        _playingFilePath = null;
        _playbackPositionMs = 0;
        _playbackDurationMs = 0;
        notifyListeners();
        break;
    }
    return null;
  }

  Future<VoiceOperationResult> startVoiceTyping({
    required void Function(String formattedText) onFinalText,
    required void Function(String code, String message) onError,
    String? localeId,
  }) async {
    _onFinalTranscript = onFinalText;
    _onVoiceTypingError = onError;

    if (kIsWeb) {
      if (_isRecording) {
        return const VoiceOperationResult.failure(
          'busy_recording',
          'Stop audio recording before starting voice typing.',
        );
      }
      if (!WebCapabilities.isSpeechSupported()) {
        return const VoiceOperationResult.failure(
          'unsupported',
          'Voice typing in the browser requires Chrome, Edge, or Safari.',
        );
      }
      _isListening = true;
      _listeningStage = 'starting';
      _partialText = '';
      notifyListeners();
      final started = WebCapabilities.startSpeech(
        localeId: localeId,
        onState: (st) {
          if (st == 'done' || st == 'idle') {
            _isListening = false;
            _listeningStage = 'idle';
            _partialText = '';
          } else {
            _isListening = true;
            _listeningStage = st;
          }
          notifyListeners();
        },
        onPartial: (rawPartial) {
          _partialText = VoiceMathFormatter.formatSpeechToNoteText(rawPartial);
          notifyListeners();
        },
        onResult: (candidates) {
          _isListening = false;
          _listeningStage = 'idle';
          _partialText = '';
          notifyListeners();
          final chosen = candidates.isNotEmpty
              ? VoiceMathFormatter.selectBestSpeechTranscript(candidates)
              : '';
          final formatted = VoiceMathFormatter.formatSpeechToNoteText(chosen);
          if (formatted.isNotEmpty) {
            _onFinalTranscript?.call(formatted);
          }
        },
        onError: (code, msg) {
          _isListening = false;
          _listeningStage = 'idle';
          _partialText = '';
          notifyListeners();
          _onVoiceTypingError?.call(code, msg);
        },
      );
      if (!started) {
        _isListening = false;
        _listeningStage = 'idle';
        notifyListeners();
        return const VoiceOperationResult.failure(
          'speech_error',
          'Unable to start browser voice typing.',
        );
      }
      return const VoiceOperationResult.success();
    }

    if (!_supportsNativeVoice) {
      return const VoiceOperationResult.failure(
        'unsupported',
        'Voice typing is supported on Android devices and modern browsers.',
      );
    }

    if (_isRecording) {
      return const VoiceOperationResult.failure(
        'busy_recording',
        'Stop audio recording before starting voice typing.',
      );
    }

    try {
      await _channel.invokeMethod('startVoiceTyping', {
        'localeId': ?localeId,
      });
      _isListening = true;
      _listeningStage = 'starting';
      _partialText = '';
      notifyListeners();
      return const VoiceOperationResult.success();
    } on PlatformException catch (e) {
      _isListening = false;
      _listeningStage = 'idle';
      notifyListeners();
      return VoiceOperationResult.failure(
        e.code,
        e.message ?? 'Unable to start voice typing.',
      );
    } on MissingPluginException {
      return const VoiceOperationResult.failure(
        'unavailable',
        'Voice typing service is not available in this environment.',
      );
    }
  }

  Future<void> stopVoiceTyping() async {
    if (kIsWeb) {
      WebCapabilities.stopSpeech();
      _isListening = false;
      _listeningStage = 'idle';
      notifyListeners();
      return;
    }
    try {
      await _channel.invokeMethod('stopVoiceTyping');
    } catch (_) {
      _isListening = false;
      _listeningStage = 'idle';
      notifyListeners();
    }
  }

  Future<void> cancelVoiceTyping() async {
    _isListening = false;
    _listeningStage = 'idle';
    _partialText = '';
    notifyListeners();
    if (kIsWeb) {
      WebCapabilities.cancelSpeech();
      return;
    }
    try {
      await _channel.invokeMethod('cancelVoiceTyping');
    } catch (_) {}
  }

  Future<VoiceOperationResult> startAudioRecording() async {
    if (kIsWeb) {
      if (_isListening) await cancelVoiceTyping();
      if (_isPlaying) await stopPlayback();
      if (!WebCapabilities.isAudioRecordingSupported()) {
        return const VoiceOperationResult.failure(
          'unsupported',
          'Microphone recording is not supported in this browser.',
        );
      }
      final res = await WebCapabilities.startRecording();
      if (res['ok'] == true) {
        _isRecording = true;
        _recordingElapsed = Duration.zero;
        _recordingStartedAt = DateTime.now();
        _recordingTimer?.cancel();
        _recordingTimer =
            Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (!_isRecording || _recordingStartedAt == null) return;
          _recordingElapsed = DateTime.now().difference(_recordingStartedAt!);
          notifyListeners();
        });
        notifyListeners();
        return const VoiceOperationResult.success();
      }
      return VoiceOperationResult.failure(
        res['code'] as String? ?? 'recorder_error',
        res['message'] as String? ?? 'Unable to record audio.',
      );
    }

    if (!_supportsNativeVoice) {
      return const VoiceOperationResult.failure(
        'unsupported',
        'Audio recording is supported on Android devices and modern browsers.',
      );
    }
    if (_isListening) {
      await cancelVoiceTyping();
    }
    if (_isPlaying) {
      await stopPlayback();
    }

    try {
      await _channel.invokeMethod('startAudioRecording');
      _isRecording = true;
      _recordingElapsed = Duration.zero;
      _recordingStartedAt = DateTime.now();
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!_isRecording || _recordingStartedAt == null) return;
        _recordingElapsed = DateTime.now().difference(_recordingStartedAt!);
        notifyListeners();
      });
      notifyListeners();
      return const VoiceOperationResult.success();
    } on PlatformException catch (e) {
      _stopRecordingTimer();
      _isRecording = false;
      notifyListeners();
      return VoiceOperationResult.failure(
        e.code,
        e.message ?? 'Unable to start audio recording.',
      );
    } on MissingPluginException {
      return const VoiceOperationResult.failure(
        'unavailable',
        'Audio recording is not available in this environment.',
      );
    }
  }

  Future<({VoiceMemoAttachment? memo, VoiceOperationResult result})>
      stopAudioRecording({required int nextIndex}) async {
    _stopRecordingTimer();
    final fallbackDuration = _recordingElapsed.inMilliseconds;
    _isRecording = false;
    _recordingElapsed = Duration.zero;
    notifyListeners();

    if (kIsWeb) {
      final res = await WebCapabilities.stopRecording();
      if (res['ok'] != true || (res['filePath'] as String? ?? '').isEmpty) {
        return (
          memo: null,
          result: VoiceOperationResult.failure(
            res['code'] as String? ?? 'recorder_empty',
            res['message'] as String? ?? 'No audio was recorded.',
          ),
        );
      }
      final now = DateTime.now();
      final durationMs =
          (res['durationMs'] as num?)?.toInt() ?? fallbackDuration;
      final memo = VoiceMemoAttachment(
        id: now.microsecondsSinceEpoch.toString(),
        filePath: res['filePath'] as String,
        title: 'Voice $nextIndex',
        durationMs: durationMs,
        createdAt: now,
      );
      return (memo: memo, result: const VoiceOperationResult.success());
    }

    try {
      final res = (await _channel.invokeMethod<Map<dynamic, dynamic>>(
              'stopAudioRecording'))
          ?.cast<String, dynamic>();
      if (res == null || (res['filePath'] as String? ?? '').isEmpty) {
        return (
          memo: null,
          result: const VoiceOperationResult.failure(
              'recorder_empty', 'No audio was recorded.'),
        );
      }
      final now = DateTime.now();
      final durationMs = (res['durationMs'] as num?)?.toInt() ?? fallbackDuration;
      final memo = VoiceMemoAttachment(
        id: now.microsecondsSinceEpoch.toString(),
        filePath: res['filePath'] as String,
        title: 'Voice $nextIndex',
        durationMs: durationMs,
        createdAt: now,
      );
      return (memo: memo, result: const VoiceOperationResult.success());
    } on PlatformException catch (e) {
      return (
        memo: null,
        result: VoiceOperationResult.failure(
          e.code,
          e.message ?? 'Failed to save recorded audio.',
        ),
      );
    } catch (_) {
      return (
        memo: null,
        result: const VoiceOperationResult.failure(
            'recorder_error', 'Failed to stop recording.'),
      );
    }
  }

  Future<void> cancelAudioRecording() async {
    _stopRecordingTimer();
    _isRecording = false;
    _recordingElapsed = Duration.zero;
    notifyListeners();
    if (kIsWeb) {
      WebCapabilities.cancelRecording();
      return;
    }
    try {
      await _channel.invokeMethod('cancelAudioRecording');
    } catch (_) {}
  }

  Future<VoiceOperationResult> togglePlayback(VoiceMemoAttachment memo) async {
    if (_isPlaying && _playingFilePath == memo.filePath) {
      await stopPlayback();
      return const VoiceOperationResult.success();
    }

    if (kIsWeb) {
      final ok = WebCapabilities.playAudio(
        memo.filePath,
        onPosition: (posMs, durMs) {
          _playingFilePath = memo.filePath;
          _playbackPositionMs = posMs;
          _playbackDurationMs = durMs > 0 ? durMs : memo.durationMs;
          _isPlaying = true;
          notifyListeners();
        },
        onEnded: () {
          _isPlaying = false;
          _playingFilePath = null;
          _playbackPositionMs = 0;
          _playbackDurationMs = 0;
          notifyListeners();
        },
        onError: (_) {
          _isPlaying = false;
          _playingFilePath = null;
          notifyListeners();
        },
      );
      if (!ok) {
        return const VoiceOperationResult.failure(
          'playback_error',
          'Unable to play voice recording in browser.',
        );
      }
      _playingFilePath = memo.filePath;
      _isPlaying = true;
      _playbackPositionMs = 0;
      _playbackDurationMs = memo.durationMs;
      notifyListeners();
      return const VoiceOperationResult.success();
    }

    if (!_supportsNativeVoice) {
      return const VoiceOperationResult.failure(
        'unsupported',
        'Audio playback is supported on Android devices and browsers.',
      );
    }

    try {
      final res = (await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'startAudioPlayback',
        {'filePath': memo.filePath, 'positionMs': 0},
      ))
          ?.cast<String, dynamic>();
      _playingFilePath = memo.filePath;
      _isPlaying = true;
      _playbackPositionMs = 0;
      _playbackDurationMs =
          (res?['durationMs'] as num?)?.toInt() ?? memo.durationMs;
      notifyListeners();
      return const VoiceOperationResult.success();
    } on PlatformException catch (e) {
      _isPlaying = false;
      _playingFilePath = null;
      notifyListeners();
      return VoiceOperationResult.failure(
        e.code,
        e.message ?? 'Unable to play voice recording.',
      );
    } on MissingPluginException {
      return const VoiceOperationResult.failure(
        'unavailable',
        'Audio playback is unavailable in this environment.',
      );
    }
  }

  Future<void> stopPlayback() async {
    final wasPlaying = _isPlaying || _playingFilePath != null;
    _isPlaying = false;
    _playingFilePath = null;
    _playbackPositionMs = 0;
    _playbackDurationMs = 0;
    notifyListeners();
    if (!wasPlaying) return;
    if (kIsWeb) {
      WebCapabilities.stopAudio();
      return;
    }
    try {
      await _channel.invokeMethod('stopAudioPlayback');
    } catch (_) {}
  }

  Future<void> deleteAudioFile(String filePath) async {
    if (filePath.isEmpty) return;
    if (_playingFilePath == filePath) {
      await stopPlayback();
    }
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('deleteAudioFile', {'filePath': filePath});
    } catch (_) {}
  }

  Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  void _stopRecordingTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    _recordingStartedAt = null;
  }

  @override
  void dispose() {
    _stopRecordingTimer();
    super.dispose();
  }
}
