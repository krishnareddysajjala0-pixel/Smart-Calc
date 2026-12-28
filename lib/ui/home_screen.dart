import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../engine/calc_engine.dart';
import '../../models/app_settings.dart';
import '../../models/keypad_models.dart';
import '../../models/note_models.dart';
import '../../models/theme_presets.dart';
import '../../services/floating_service.dart';
import '../../services/sound_haptic_service.dart';
import '../../state/app_controller.dart';
import 'widgets/floating_overlay_card.dart';
import 'widgets/keypad_panel.dart';
import 'widgets/result_detail_dialog.dart';
import 'widgets/syntax_text_controller.dart';
import 'screens/files_screen.dart';
import 'screens/help_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/user_extensions_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final FocusNode _editorFocus = FocusNode();
  final ScrollController _sheetScrollCtrl = ScrollController();
  late SyntaxTextController _editorCtrl;

  bool _showKeypad = true;
  bool _isTextKeyboardMode = false; // false = 123 custom keypad, true = ABC IME
  bool _draftsExpandedInDrawer = true;
  int _lastCaretLine = 0;
  bool _pendingScrollCaretIntoView = false;
  int _scrollRequestToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
    _editorCtrl = SyntaxTextController(
      calcEngine: widget.controller.calcEngine,
      settings: widget.controller.settings,
      themeColors: CalcThemePresets.iosTitanium,
      text: widget.controller.currentText,
    );
    widget.controller.addListener(_onControllerChanged);
    _editorCtrl.addListener(_onSelectionChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    widget.controller.removeListener(_onControllerChanged);
    _editorCtrl.removeListener(_onSelectionChanged);
    _editorCtrl.dispose();
    _editorFocus.dispose();
    _sheetScrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      FloatingWidgetServiceBridge.readFloatingNoteText().then((txt) {
        if (txt != null && txt != widget.controller.currentText) {
          widget.controller.updateText(txt, autoRemapLineRefs: false);
        }
      });
    }
  }

  static String _normalizeNewlines(String input) {
    if (!input.contains('\r') &&
        !input.contains('\u2028') &&
        !input.contains('\u2029')) {
      return input;
    }
    return input
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\u2028', '\n')
        .replaceAll('\u2029', '\n');
  }

  static List<List<TextSpan>> _splitTextSpanByNewline(
    TextSpan root,
    TextStyle baseStyle,
  ) {
    final lines = <List<TextSpan>>[<TextSpan>[]];

    void walk(TextSpan span, TextStyle inheritedStyle) {
      final effectiveStyle =
          span.style != null ? inheritedStyle.merge(span.style) : inheritedStyle;
      final text = span.text;
      if (text != null && text.isNotEmpty) {
        final parts = _normalizeNewlines(text).split('\n');
        for (int i = 0; i < parts.length; i++) {
          if (i > 0) {
            lines.add(<TextSpan>[]);
          }
          if (parts[i].isNotEmpty) {
            lines.last.add(TextSpan(text: parts[i], style: effectiveStyle));
          }
        }
      }
      final children = span.children;
      if (children != null) {
        for (final child in children) {
          if (child is TextSpan) {
            walk(child, effectiveStyle);
          }
        }
      }
    }

    walk(root, baseStyle);
    return lines;
  }

  void _scheduleScrollCaretIntoView(
    List<double> lineTops,
    List<double> lineHeights,
    int caretLine,
  ) {
    if (!_pendingScrollCaretIntoView) return;
    if (caretLine < 0 ||
        caretLine >= lineTops.length ||
        caretLine >= lineHeights.length) {
      return;
    }
    final targetTop = lineTops[caretLine];
    final targetBottom = targetTop + lineHeights[caretLine] + 16.0;
    final token = ++_scrollRequestToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _scrollRequestToken) return;
      _pendingScrollCaretIntoView = false;
      if (!_sheetScrollCtrl.hasClients) return;
      final pos = _sheetScrollCtrl.position;
      if (!pos.hasViewportDimension) return;
      final viewH = pos.viewportDimension;
      final cur = pos.pixels;
      if (targetBottom > cur + viewH) {
        final dest = (targetBottom - viewH).clamp(0.0, pos.maxScrollExtent);
        if ((dest - cur).abs() > 0.5) {
          _sheetScrollCtrl.jumpTo(dest);
        }
      } else if (targetTop - 8.0 < cur) {
        final dest = (targetTop - 8.0).clamp(0.0, pos.maxScrollExtent);
        if ((dest - cur).abs() > 0.5) {
          _sheetScrollCtrl.jumpTo(dest);
        }
      }
    });
  }

  bool _hasOtherEditableFocus() {
    if (_editorFocus.hasFocus) return false;
    final primaryCtx = FocusManager.instance.primaryFocus?.context;
    if (primaryCtx == null) return false;
    return primaryCtx.widget is EditableText ||
        primaryCtx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _focusEditorAfterKeystroke() {
    if (kIsWeb) {
      Future<void>.delayed(const Duration(milliseconds: 40), () {
        if (mounted && !_editorFocus.hasFocus) {
          _editorFocus.requestFocus();
        }
      });
    } else if (!_editorFocus.hasFocus) {
      _editorFocus.requestFocus();
    }
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (!mounted || (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return false;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) return false;
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    if (_hasOtherEditableFocus()) return false;

    final key = event.logicalKey;
    final isNumpadEnter = key == LogicalKeyboardKey.numpadEnter ||
        event.physicalKey == PhysicalKeyboardKey.numpadEnter;
    final isWebMobileNoTextInput = kIsWeb &&
        !_isTextKeyboardMode &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android);

    // Ensure NumpadEnter (including when Web reports location 0 / Enter) and
    // Enter under TextInputType.none on mobile web always insert a newline.
    if (isNumpadEnter ||
        (key == LogicalKeyboardKey.enter &&
            (!_editorFocus.hasFocus || isWebMobileNoTextInput))) {
      _insertTextAtCursor('\n', requestFocus: false);
      _focusEditorAfterKeystroke();
      return true;
    }

    if (!_editorFocus.hasFocus) {
      if (key == LogicalKeyboardKey.backspace) {
        _handleKeypadAction(KeypadActionCatalog.aBackspace);
        _focusEditorAfterKeystroke();
        return true;
      }
      final ch = event.character;
      if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 32) {
        _insertTextAtCursor(ch, requestFocus: false);
        _focusEditorAfterKeystroke();
        return true;
      }
    }
    return false;
  }

  void _onSelectionChanged() {
    if (!mounted) return;
    final nextLine =
        _currentCaretLineIndex(_editorCtrl.text, _editorCtrl.selection);
    if (widget.controller.settings.caretRowHighlighting ||
        nextLine != _lastCaretLine) {
      _lastCaretLine = nextLine;
      setState(() {});
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_editorCtrl.text != widget.controller.currentText) {
      final sel = _editorCtrl.selection;
      final newLen = widget.controller.currentText.length;
      _editorCtrl.value = TextEditingValue(
        text: widget.controller.currentText,
        selection: TextSelection.collapsed(
          offset: sel.baseOffset.clamp(0, newLen),
        ),
      );
    }
    setState(() {});
  }

  String? _resolveFontFamily(String pref) {
    switch (pref) {
      case 'Monospace':
        return 'monospace';
      case 'Serif':
        return 'serif';
      default:
        return null;
    }
  }

  void _insertTextAtCursor(
    String rawInsert, {
    int cursorShiftBack = 0,
    bool allowSmartSpaces = true,
    bool requestFocus = true,
  }) {
    final val = _editorCtrl.value;
    final text = val.text;
    final start =
        val.selection.isValid ? val.selection.start.clamp(0, text.length) : text.length;
    final end =
        val.selection.isValid ? val.selection.end.clamp(0, text.length) : text.length;

    String insert = rawInsert;
    if (allowSmartSpaces &&
        widget.controller.settings.insertSmartSpaces &&
        ['+', '-', '*', '/', '=', 'mod'].contains(rawInsert)) {
      final before = start > 0 ? text[start - 1] : '';
      final needLeft = before.isNotEmpty && before != ' ' && before != '\n' && before != '(';
      insert = '${needLeft ? ' ' : ''}$rawInsert ';
    }

    final next = text.replaceRange(start, end, insert);
    final nextOffset = (start + insert.length - cursorShiftBack).clamp(0, next.length);
    _pendingScrollCaretIntoView = true;
    _editorCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: nextOffset),
    );
    widget.controller.updateText(
      next,
      prevSelection: val.selection,
    );
    if (requestFocus && !_isTextKeyboardMode && !_editorFocus.hasFocus) {
      _editorFocus.requestFocus();
    }
  }

  void _switchTo123Mode() {
    SystemChannels.textInput.invokeMethod('TextInput.hide');
    if (_editorFocus.hasFocus) {
      _editorFocus.unfocus();
    }
    setState(() {
      _isTextKeyboardMode = false;
      _showKeypad = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _editorFocus.requestFocus();
    });
  }

  void _switchToAbcMode() {
    final prevSel = _editorCtrl.selection;
    if (_editorFocus.hasFocus) {
      _editorFocus.unfocus();
    }
    setState(() {
      _isTextKeyboardMode = true;
      _showKeypad = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final len = _editorCtrl.text.length;
      if (prevSel.isValid) {
        _editorCtrl.selection = TextSelection(
          baseOffset: prevSel.baseOffset.clamp(0, len),
          extentOffset: prevSel.extentOffset.clamp(0, len),
        );
      }
      _editorFocus.requestFocus();
      SystemChannels.textInput.invokeMethod('TextInput.show');
    });
  }

  void _handleKeypadAction(KeypadAction action) {
    final val = _editorCtrl.value;
    final text = val.text;
    final start =
        val.selection.isValid ? val.selection.start.clamp(0, text.length) : text.length;
    final end =
        val.selection.isValid ? val.selection.end.clamp(0, text.length) : text.length;

    switch (action.type) {
      case KeypadActionType.insertText:
        if (action.insertValue == '()') {
          _insertTextAtCursor('()', cursorShiftBack: 1);
        } else {
          _insertTextAtCursor(action.insertValue);
        }
        break;
      case KeypadActionType.insertFunction:
        _insertTextAtCursor('${action.insertValue}()', cursorShiftBack: 1);
        break;
      case KeypadActionType.insertLineRef:
        _insertTextAtCursor(widget.controller.settings.lineRefSymbol);
        break;
      case KeypadActionType.insertSubtotal:
        _insertTextAtCursor(widget.controller.settings.subtotalKeyword);
        break;
      case KeypadActionType.enter:
        _insertTextAtCursor('\n');
        break;
      case KeypadActionType.backspace:
        _pendingScrollCaretIntoView = true;
        if (start != end) {
          final next = text.replaceRange(start, end, '');
          _editorCtrl.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: start),
          );
          widget.controller.updateText(next, prevSelection: val.selection);
        } else if (start > 0) {
          final next = text.replaceRange(start - 1, start, '');
          _editorCtrl.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: start - 1),
          );
          widget.controller.updateText(next, prevSelection: val.selection);
        }
        break;
      case KeypadActionType.clearAll:
        _pendingScrollCaretIntoView = true;
        _editorCtrl.value = const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        );
        widget.controller.updateText('', prevSelection: val.selection);
        break;
      case KeypadActionType.clearLine:
        _pendingScrollCaretIntoView = true;
        final lineStart = _lineStartOffset(text, start);
        final lineEnd = _lineEndOffset(text, end);
        final next = text.replaceRange(lineStart, lineEnd, '');
        _editorCtrl.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: lineStart),
        );
        widget.controller.updateText(next, prevSelection: val.selection);
        break;
      case KeypadActionType.moveLeft:
        _pendingScrollCaretIntoView = true;
        final nextPos = (start - 1).clamp(0, text.length);
        _editorCtrl.selection = TextSelection.collapsed(offset: nextPos);
        break;
      case KeypadActionType.moveRight:
        _pendingScrollCaretIntoView = true;
        final nextPos = (end + 1).clamp(0, text.length);
        _editorCtrl.selection = TextSelection.collapsed(offset: nextPos);
        break;
      case KeypadActionType.moveLineStart:
        _editorCtrl.selection =
            TextSelection.collapsed(offset: _lineStartOffset(text, start));
        break;
      case KeypadActionType.moveLineEnd:
        _editorCtrl.selection =
            TextSelection.collapsed(offset: _lineEndOffset(text, end));
        break;
      case KeypadActionType.selectLineStart:
        _editorCtrl.selection = TextSelection(
          baseOffset: start,
          extentOffset: _lineStartOffset(text, start),
        );
        break;
      case KeypadActionType.selectLineEnd:
        _editorCtrl.selection = TextSelection(
          baseOffset: start,
          extentOffset: _lineEndOffset(text, end),
        );
        break;
    }
  }

  int _lineStartOffset(String text, int offset) {
    if (offset <= 0) return 0;
    final prevNl = text.lastIndexOf('\n', offset - 1);
    return prevNl == -1 ? 0 : prevNl + 1;
  }

  int _lineEndOffset(String text, int offset) {
    final nextNl = text.indexOf('\n', offset);
    return nextNl == -1 ? text.length : nextNl;
  }

  int _currentCaretLineIndex(String text, TextSelection sel) {
    if (!sel.isValid) return 0;
    final pos = sel.baseOffset.clamp(0, text.length);
    return '\n'.allMatches(text.substring(0, pos)).length;
  }

  Future<void> _handleVoiceTypingTap() async {
    final voice = widget.controller.voiceService;
    if (voice.isListening) {
      await voice.stopVoiceTyping();
      return;
    }
    final res = await voice.startVoiceTyping(
      onFinalText: _insertRecognizedSpeech,
      onError: (code, message) {
        if (!mounted) return;
        _showVoiceSnackBar(
          message,
          permanentlyDenied: code == 'permission_permanently_denied',
        );
      },
    );
    if (!res.ok && mounted) {
      _showVoiceSnackBar(
        res.errorMessage ?? 'Unable to start voice typing.',
        permanentlyDenied: res.isPermanentlyDenied,
      );
    }
  }

  Future<void> _handleRecordAudioTap() async {
    final voice = widget.controller.voiceService;
    if (voice.isRecording) {
      final stopped = await voice.stopAudioRecording(
        nextIndex: widget.controller.currentVoiceMemos.length + 1,
      );
      if (!stopped.result.ok) {
        if (mounted) {
          _showVoiceSnackBar(
            stopped.result.errorMessage ?? 'Failed to record audio.',
            permanentlyDenied: stopped.result.isPermanentlyDenied,
          );
        }
        return;
      }
      final memo = stopped.memo;
      if (memo != null) {
        await widget.controller.addVoiceMemo(memo);
        if (mounted) {
          final isSavedNote = widget.controller.currentFile != null;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isSavedNote
                    ? 'Recorded "${memo.title}" (${memo.formattedDuration}) and updated note'
                    : 'Recorded "${memo.title}" (${memo.formattedDuration}) — tap Save to store note & audio',
              ),
            ),
          );
        }
      }
      return;
    }

    final res = await voice.startAudioRecording();
    if (!res.ok && mounted) {
      _showVoiceSnackBar(
        res.errorMessage ?? 'Unable to start audio recording.',
        permanentlyDenied: res.isPermanentlyDenied,
      );
    }
  }

  Future<void> _handleCancelVoiceAction() async {
    final voice = widget.controller.voiceService;
    if (voice.isRecording) {
      await voice.cancelAudioRecording();
    } else if (voice.isListening) {
      await voice.cancelVoiceTyping();
    }
  }

  void _insertRecognizedSpeech(String spokenText) {
    if (!mounted || spokenText.isEmpty) return;
    final val = _editorCtrl.value;
    final text = val.text;
    final start = val.selection.isValid
        ? val.selection.start.clamp(0, text.length)
        : text.length;
    final end = val.selection.isValid
        ? val.selection.end.clamp(0, text.length)
        : text.length;
    final before = start > 0 ? text[start - 1] : '';
    final needsLeadingSpace = before.isNotEmpty &&
        before != ' ' &&
        before != '\n' &&
        before != '(' &&
        !spokenText.startsWith('\n') &&
        !spokenText.startsWith('%');
    final after = end < text.length ? text[end] : '';
    final needsTrailingSpace = !spokenText.endsWith('\n') &&
        !spokenText.endsWith(' ') &&
        !spokenText.endsWith('(') &&
        after != ' ';
    final insertText =
        '${needsLeadingSpace ? ' ' : ''}$spokenText${needsTrailingSpace ? ' ' : ''}';
    _insertTextAtCursor(
      insertText,
      allowSmartSpaces: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _editorFocus.requestFocus();
      if (_isTextKeyboardMode) {
        SystemChannels.textInput.invokeMethod('TextInput.show');
      }
    });
  }

  Future<void> _shareCurrentNoteToWhatsApp() async {
    final title = widget.controller.currentFile?.title ?? 'Smart Calc Note';
    final hasText = widget.controller.currentText.trim().isNotEmpty;
    final noteText =
        hasText ? widget.controller.exportNoteText(includeResults: true) : '';
    final memos = widget.controller.currentVoiceMemos;
    final audioPaths = memos.map((m) => m.filePath).toList();

    final status = await SoundHapticService.shareFileToWhatsApp(
      title: title,
      text: noteText,
      audioPaths: audioPaths,
    );
    if (status == 'whatsapp' || status == 'cancelled') return;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'not_installed'
                ? 'WhatsApp is not installed — opening share options'
                : 'Could not open WhatsApp directly — opening share options',
          ),
        ),
      );
    }

    await SharePlus.instance.share(
      ShareParams(
        text: noteText.isNotEmpty ? noteText : null,
        files: audioPaths.isNotEmpty
            ? audioPaths.map((p) => XFile(p)).toList()
            : null,
        subject: title,
      ),
    );
  }

  void _showVoiceSnackBar(String message, {bool permanentlyDenied = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: permanentlyDenied
            ? SnackBarAction(
                label: 'SETTINGS',
                onPressed: () =>
                    widget.controller.voiceService.openAppSettings(),
              )
            : null,
      ),
    );
  }

  Future<void> _showVoiceMemoOptions(VoiceMemoAttachment memo) async {
    final renameCtrl = TextEditingController(text: memo.title);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.graphic_eq_rounded),
              title: Text(memo.title,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Duration ${memo.formattedDuration}'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename Audio Clip'),
              onTap: () async {
                Navigator.of(ctx).pop();
                String? err;
                final next = await showDialog<String>(
                  context: context,
                  builder: (dlgCtx) => StatefulBuilder(
                    builder: (dlgCtx, setDlg) => AlertDialog(
                      title: const Text('Rename Voice Clip'),
                      content: TextField(
                        controller: renameCtrl,
                        autofocus: true,
                        onChanged: (_) {
                          if (err != null) setDlg(() => err = null);
                        },
                        decoration: InputDecoration(
                          labelText: 'Title',
                          errorText: err,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dlgCtx).pop(),
                          child: const Text('CANCEL'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            final trimmed = renameCtrl.text.trim();
                            if (trimmed.isEmpty) {
                              setDlg(() => err = 'Title cannot be empty');
                              return;
                            }
                            Navigator.of(dlgCtx).pop(trimmed);
                          },
                          child: const Text('SAVE'),
                        ),
                      ],
                    ),
                  ),
                );
                if (next != null && next.isNotEmpty) {
                  await widget.controller.renameVoiceMemo(memo.id, next);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Share Voice Recording'),
              onTap: () async {
                Navigator.of(ctx).pop();
                await SharePlus.instance.share(
                  ShareParams(
                    files: [XFile(memo.filePath)],
                    subject: memo.title,
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete Voice Clip',
                  style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.of(ctx).pop();
                await widget.controller.removeVoiceMemo(memo.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSaveDialog() async {
    if (!widget.controller.hasSaveableContent) {
      await showDialog<void>(
        context: context,
        builder: (errCtx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red),
              SizedBox(width: 8),
              Expanded(child: Text('Empty File')),
            ],
          ),
          content: const Text(
            'Cannot save a file with empty data. Please enter calculations or notes first.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(errCtx).pop();
                _openFilesScreen();
              },
              child: const Text('BROWSE FILES'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(errCtx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final existing = widget.controller.currentFile;
    final hasOnlyAudio = widget.controller.currentText.trim().isEmpty &&
        widget.controller.currentVoiceMemos.isNotEmpty;
    final now = DateTime.now();
    final defaultTitle = hasOnlyAudio
        ? 'Voice Note ${now.month}-${now.day} ${now.hour}:${now.minute.toString().padLeft(2, '0')}'
        : 'Note ${now.month}-${now.day} ${now.hour}:${now.minute.toString().padLeft(2, '0')}';
    final titleCtrl = TextEditingController(
      text: existing?.title ?? defaultTitle,
    );
    String? selectedFolderId = existing?.folderId;
    String? nameError;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Save Note'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                onChanged: (_) {
                  if (nameError != null) setDlg(() => nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'File Name',
                  errorText: nameError,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (widget.controller.currentVoiceMemos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.mic_rounded,
                        size: 16,
                        color: Theme.of(ctx).colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Includes ${widget.controller.currentVoiceMemos.length} attached voice recording(s)',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                isExpanded: true,
                initialValue: selectedFolderId,
                decoration: const InputDecoration(
                  labelText: 'Folder',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Root (No Folder)'),
                  ),
                  ...widget.controller.folders.map(
                    (f) => DropdownMenuItem<String?>(
                      value: f.id,
                      child: Text(f.name),
                    ),
                  ),
                ],
                onChanged: (v) => setDlg(() => selectedFolderId = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _openFilesScreen();
              },
              child: const Text('BROWSE FILES'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) {
                  setDlg(() => nameError = 'Please enter a file name');
                  return;
                }
                if (!widget.controller.hasSaveableContent) {
                  setDlg(() => nameError = 'Cannot save empty data');
                  return;
                }
                try {
                  await widget.controller
                      .saveCurrentAsFile(title, folderId: selectedFolderId);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    final audioCount =
                        widget.controller.currentVoiceMemos.length;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(audioCount > 0
                            ? 'Saved "$title" with $audioCount voice clip(s)'
                            : 'Saved "$title"'),
                      ),
                    );
                  }
                } on FormatException catch (e) {
                  setDlg(() => nameError = e.message);
                }
              },
              child: const Text('SAVE'),
            ),
          ],
        ),
      ),
    );
  }

  void _showExportMenu() {
    if (!widget.controller.hasSaveableContent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nothing to export — note is empty.'),
        ),
      );
      return;
    }
    final memos = widget.controller.currentVoiceMemos;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                dense: true,
                title: Text('Export Note',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              ListTile(
                dense: true,
                leading:
                    const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
                title: const Text('Share to WhatsApp'),
                subtitle: Text(memos.isNotEmpty
                    ? 'Send note file & ${memos.length} voice recording(s)'
                    : 'Send note file & results to WhatsApp'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _shareCurrentNoteToWhatsApp();
                },
              ),
              if (widget.controller.currentText.trim().isNotEmpty) ...[
                if (kIsWeb)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.download_rounded),
                    title: const Text('Download as .txt File'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      final title =
                          widget.controller.currentFile?.title ?? 'Smart_Calc_Note';
                      final content = widget.controller
                          .exportNoteText(includeResults: true);
                      SoundHapticService.downloadTextFile('$title.txt', content);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Downloaded $title.txt')),
                      );
                    },
                  ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.share),
                  title: const Text('Share with Calculations & Results'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    SharePlus.instance.share(
                      ShareParams(
                        text: widget.controller
                            .exportNoteText(includeResults: true),
                        subject: widget.controller.currentFile?.title ??
                            'Smart Calc note',
                      ),
                    );
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.notes),
                  title: const Text('Share Expressions Only'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    SharePlus.instance.share(
                      ShareParams(
                        text: widget.controller
                            .exportNoteText(includeResults: false),
                        subject: widget.controller.currentFile?.title ??
                            'Smart Calc note',
                      ),
                    );
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.copy),
                  title: const Text('Copy All (Expressions + Results)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Clipboard.setData(ClipboardData(
                        text: widget.controller
                            .exportNoteText(includeResults: true)));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied note and results')),
                    );
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.content_copy),
                  title: const Text('Copy Expressions Only'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Clipboard.setData(ClipboardData(
                        text: widget.controller
                            .exportNoteText(includeResults: false)));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Copied expressions')),
                    );
                  },
                ),
              ],
              if (memos.isNotEmpty)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.audiotrack_outlined),
                  title: Text('Share Voice Recordings (${memos.length})'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    SharePlus.instance.share(
                      ShareParams(
                        files: memos.map((m) => XFile(m.filePath)).toList(),
                        subject: widget.controller.currentFile?.title ??
                            'Smart Calc audio',
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFilesScreen({int initialTab = 0}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FilesScreen(
          controller: widget.controller,
          initialTab: initialTab,
        ),
      ),
    );
  }

  void _openSettingsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(controller: widget.controller),
      ),
    );
  }

  void _openHelpScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HelpScreen(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final systemDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final theme = settings.activeTheme(systemDark);
    final eval = widget.controller.evalResult;

    _editorCtrl.updateConfig(
      settings: settings,
      themeColors: theme,
      knownVars: eval.variables.keys.toSet(),
      userConstants: widget.controller.userConstants,
      userFunctions: widget.controller.userFunctions,
    );

    final openFile = widget.controller.currentFile;
    final titleText = openFile?.title ?? 'Smart Calc';
    final fontFam = _resolveFontFamily(settings.fontFamily);
    final caretLine =
        _currentCaretLineIndex(_editorCtrl.text, _editorCtrl.selection);
    final lineItemCount = widget.controller.countLineItemValuesForLine(caretLine);
    final saveIconColor =
        theme.isDark ? const Color(0xFF30D158) : const Color(0xFF1B9A3E);

    final screenW = MediaQuery.sizeOf(context).width;
    final useCenteredWebFrame = screenW > 1060;

    final scaffold = Scaffold(
      key: _scaffoldKey,
      backgroundColor: Color(theme.frameColor),
      appBar: settings.showActionBar
          ? AppBar(
              backgroundColor: Color(theme.actionBarBg),
              foregroundColor: Color(theme.actionBarText),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(0.7),
                child: Container(
                  height: 0.7,
                  color: Color(theme.buttonBorder).withAlpha(180),
                ),
              ),
              leading: IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              title: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFF9F0A), Color(0xFFFF6B00)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      '=',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      titleText,
                      overflow: settings.ellipsizeLongFilename
                          ? TextOverflow.ellipsis
                          : TextOverflow.clip,
                      style: TextStyle(
                        color: Color(theme.actionBarText),
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Tooltip(
                    message: 'Items on current line',
                    child: Container(
                      key: const Key('line_item_count_badge'),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: theme.isDark
                            ? const Color(0xFF0A84FF)
                            : const Color(0xFF007AFF),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '$lineItemCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.add_circle_outline,
                      color: Color(theme.actionBarText)),
                  tooltip: 'New File',
                  onPressed: () async {
                    await widget.controller.newFile();
                    if (mounted) {
                      _editorCtrl.value = const TextEditingValue(
                        text: '',
                        selection: TextSelection.collapsed(offset: 0),
                      );
                    }
                  },
                ),
                IconButton(
                  key: const Key('appbar_save_button'),
                  icon: Icon(Icons.save_rounded, color: saveIconColor),
                  tooltip: 'Save / Files',
                  onPressed: _showSaveDialog,
                ),
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Settings',
                  onPressed: _openSettingsScreen,
                ),
              ],
            )
          : null,
      drawer: _buildNavigationDrawer(theme, settings),
      body: SafeArea(
        top: !settings.showActionBar,
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: _buildWorkspaceArea(theme, settings, eval, fontFam),
                ),
                KeypadPanel(
                  controller: widget.controller,
                  theme: theme,
                  showKeypad: _showKeypad,
                  isTextKeyboardMode: _isTextKeyboardMode,
                  onAction: _handleKeypadAction,
                  onInsertRaw: (txt) => _insertTextAtCursor(
                    txt,
                    allowSmartSpaces: !_isTextKeyboardMode,
                  ),
                  onSwitchTo123: _switchTo123Mode,
                  onSwitchToAbc: _switchToAbcMode,
                  onToggleHideKeypad: () {
                    setState(() {
                      if (_isTextKeyboardMode) {
                        _isTextKeyboardMode = false;
                        _showKeypad = true;
                      } else {
                        _showKeypad = !_showKeypad;
                      }
                    });
                    if (_isTextKeyboardMode) {
                      SystemChannels.textInput.invokeMethod('TextInput.hide');
                    } else if (!_showKeypad) {
                      FocusScope.of(context).unfocus();
                    }
                  },
                  onTapTotal: () {
                    showDialog(
                      context: context,
                      builder: (_) => ResultDetailDialog(
                        lineNumber: null,
                        value: eval.total,
                        settings: settings,
                        theme: theme,
                      ),
                    );
                  },
                  onOpenCustomizeLists: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => UserExtensionsScreen(
                          controller: widget.controller,
                          initialTab: 3,
                        ),
                      ),
                    );
                  },
                  onTapVoiceTyping: _handleVoiceTypingTap,
                  onTapRecordAudio: _handleRecordAudioTap,
                  onCancelVoiceAction: _handleCancelVoiceAction,
                ),
              ],
            ),
            if (widget.controller.inAppFloatingVisible)
              FloatingOverlayCard(
                controller: widget.controller,
                onOpenFiles: _openFilesScreen,
                onClose: () => widget.controller.toggleInAppFloatingWidget(false),
              ),
          ],
        ),
      ),
    );

    if (useCenteredWebFrame) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: theme.isDark
                ? const [Color(0xFF0B1020), Color(0xFF141C34)]
                : const [Color(0xFFE7ECF5), Color(0xFFF3F6FB)],
          ),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000, maxHeight: 920),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Color(theme.buttonBorder).withAlpha(180),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(theme.isDark ? 120 : 32),
                  blurRadius: 36,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: scaffold,
          ),
        ),
      );
    }
    return scaffold;
  }

  Widget _buildWorkspaceArea(
    CalcThemeColors theme,
    AppSettings settings,
    SheetEvalResult eval,
    String? fontFam,
  ) {
    final textStyle = TextStyle(
      fontSize: settings.textSize,
      fontFamily: fontFam,
      height: 1.4,
      color: Color(theme.editorText),
    );
    final strutStyle = StrutStyle(
      fontSize: settings.textSize,
      fontFamily: fontFam,
      height: 1.4,
      forceStrutHeight: true,
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final singleLineTp = TextPainter(
      text: TextSpan(text: ' ', style: textStyle),
      strutStyle: strutStyle,
      textScaler: textScaler,
      textDirection: TextDirection.ltr,
    )..layout();
    final singleLineHeight = math.max(
      textScaler.scale(settings.textSize * 1.4),
      singleLineTp.height,
    );
    final rawLines = _normalizeNewlines(_editorCtrl.text).split('\n');
    final caretLine = _currentCaretLineIndex(_editorCtrl.text, _editorCtrl.selection);

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: BoxDecoration(
        color: Color(theme.editorBg),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Color(theme.buttonBorder).withAlpha(theme.isDark ? 120 : 180),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(theme.isDark ? 65 : 14),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final totalW = constraints.maxWidth;
                  final gutterW = settings.showLineNumbers ? 38.0 : 0.0;
                  final usableW = math.max(120.0, totalW - gutterW - 2.0);
                  final editorColW = usableW * 0.67;
                  final resultsColW = usableW * 0.33;
                  // Match RenderEditable inner wrap width: contentPadding (20) + caret margin (3).
                  final editorInnerW = math.max(40.0, editorColW - 23.0);
                  final styledRootSpan = _editorCtrl.buildTextSpan(
                    context: context,
                    style: textStyle,
                    withComposing: false,
                  );
                  final lineSpans = _splitTextSpanByNewline(
                    styledRootSpan,
                    textStyle,
                  );

                  // Compute exact top offset & height of each logical line using TextPainter
                  final lineHeights = <double>[];
                  final lineTops = <double>[];
                  double curY = 10.0; // matches top padding of TextField

                  for (int i = 0; i < rawLines.length; i++) {
                    lineTops.add(curY);
                    final lineText = rawLines[i];
                    double h = singleLineHeight;
                    if (lineText.isNotEmpty) {
                      final spanForLine =
                          i < lineSpans.length && lineSpans[i].isNotEmpty
                              ? TextSpan(
                                  style: textStyle,
                                  children: lineSpans[i],
                                )
                              : TextSpan(text: lineText, style: textStyle);
                      final tp = TextPainter(
                        text: spanForLine,
                        strutStyle: strutStyle,
                        textScaler: textScaler,
                        textDirection: TextDirection.ltr,
                      )..layout(maxWidth: editorInnerW);
                      h = math.max(singleLineHeight, tp.height);
                    }
                    lineHeights.add(h);
                    curY += h;
                  }
                  _scheduleScrollCaretIntoView(
                    lineTops,
                    lineHeights,
                    caretLine,
                  );

                  final contentHeight = curY + 12.0;
                  final minViewportHeight = constraints.maxHeight;
                  final sheetHeight = math.max(contentHeight, minViewportHeight);

                  return SingleChildScrollView(
                    controller: _sheetScrollCtrl,
                    child: SizedBox(
                      height: sheetHeight,
                      child: CustomPaint(
                        painter: _SheetLinesPainter(
                          lineTops: lineTops,
                          lineHeights: lineHeights,
                          singleLineHeight: singleLineHeight,
                          sheetHeight: sheetHeight,
                          caretLine: settings.caretRowHighlighting ? caretLine : -1,
                          caretColor: Color(theme.caretRowBg),
                          showRuledLine: settings.showRuledLine,
                          ruledColor: Color(theme.ruledLineColor),
                          gutterWidth: gutterW,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (settings.showLineNumbers)
                              Container(
                                width: gutterW,
                                height: sheetHeight,
                                color: Color(theme.lineNoBg).withAlpha(
                                    settings.caretRowHighlighting ? 225 : 255),
                                child: Stack(
                                  children: [
                                    // Dynamic serial numbers: show ONLY active lines (1..rawLines.length);
                                    // advancing to a new line reveals the next serial number automatically.
                                    for (int i = 0; i < rawLines.length; i++)
                                      Positioned(
                                        top: lineTops[i],
                                        left: 4,
                                        right: 4,
                                        height: singleLineHeight,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => _insertTextAtCursor(
                                              '${settings.lineRefSymbol}${i + 1}'),
                                          child: Container(
                                            alignment: Alignment.center,
                                            decoration: (i == caretLine &&
                                                    settings.caretRowHighlighting)
                                                ? BoxDecoration(
                                                    color: Color(theme.keypadMenuColor)
                                                        .withAlpha(28),
                                                    borderRadius:
                                                        BorderRadius.circular(8),
                                                  )
                                                : null,
                                            child: Text(
                                              '${i + 1}',
                                              style: TextStyle(
                                                fontSize: settings.lineNoTextSize - 1,
                                                fontFamily: fontFam,
                                                fontWeight: i == caretLine
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: i == caretLine
                                                    ? Color(theme.keypadMenuColor)
                                                    : Color(theme.lineNoText),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            if (settings.showLineNumbers)
                              Container(
                                width: 0.8,
                                height: sheetHeight,
                                color: Color(theme.ruledLineColor).withAlpha(160),
                              ),
                            // Editor Column
                            SizedBox(
                              width: editorColW,
                              height: sheetHeight,
                              child: TextField(
                                controller: _editorCtrl,
                                focusNode: _editorFocus,
                                autofocus: kIsWeb &&
                                    defaultTargetPlatform !=
                                        TargetPlatform.android &&
                                    defaultTargetPlatform != TargetPlatform.iOS,
                                maxLines: null,
                                keyboardType: (_isTextKeyboardMode ||
                                        (kIsWeb &&
                                            defaultTargetPlatform !=
                                                TargetPlatform.android &&
                                            defaultTargetPlatform !=
                                                TargetPlatform.iOS))
                                    ? TextInputType.multiline
                                    : TextInputType.none,
                                textInputAction: TextInputAction.newline,
                                cursorWidth: 2.0,
                                onTap: () {
                                  if (_isTextKeyboardMode) {
                                    SystemChannels.textInput
                                        .invokeMethod('TextInput.show');
                                  }
                                },
                                onEditingComplete: () {},
                                onSubmitted: (_) => _insertTextAtCursor('\n'),
                                style: textStyle,
                                strutStyle: strutStyle,
                                cursorColor: Color(theme.keypadMenuColor),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 10),
                                ),
                                onChanged: (val) {
                                  final normalized = _normalizeNewlines(val);
                                  if (normalized != val) {
                                    final sel = _editorCtrl.selection;
                                    final nextPos = sel.baseOffset
                                        .clamp(0, normalized.length);
                                    _editorCtrl.value = TextEditingValue(
                                      text: normalized,
                                      selection: TextSelection.collapsed(
                                          offset: nextPos),
                                    );
                                  }
                                  _pendingScrollCaretIntoView = true;
                                  widget.controller.updateText(
                                    normalized,
                                    prevSelection: _editorCtrl.selection,
                                  );
                                },
                              ),
                            ),
                            // Soft Divider between Editor and Results
                            Container(
                              width: 0.8,
                              height: sheetHeight,
                              color: Color(theme.ruledLineColor).withAlpha(160),
                            ),
                            // Results Column
                            SizedBox(
                              width: resultsColW,
                              height: sheetHeight,
                              child: Stack(
                                children: [
                                  for (int i = 0; i < eval.lines.length; i++)
                                    if (i < lineTops.length &&
                                        eval.lines[i].formattedResult.isNotEmpty)
                                      Positioned(
                                        top: lineTops[i],
                                        left: 0,
                                        right: 0,
                                        height: lineHeights[i],
                                        child: InkWell(
                                          onTap: () {
                                            final r = eval.lines[i];
                                            if (r.hasNumericResult) {
                                              showDialog(
                                                context: context,
                                                builder: (_) => ResultDetailDialog(
                                                  lineNumber: r.lineNumber,
                                                  value: r.value!,
                                                  settings: settings,
                                                  theme: theme,
                                                  onInsertLineRef: () =>
                                                      _insertTextAtCursor(
                                                          '${settings.lineRefSymbol}${r.lineNumber}'),
                                                ),
                                              );
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10),
                                            child: Align(
                                              alignment: settings.resultAlignment ==
                                                      ResultAlignment.left
                                                  ? Alignment.topLeft
                                                  : Alignment.topRight,
                                              child: Text(
                                                eval.lines[i].formattedResult,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: settings.resultTextSize,
                                                  fontFamily: fontFam,
                                                  height: 1.4,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures()
                                                  ],
                                                  fontWeight: eval
                                                              .lines[i].isSubtotal ||
                                                          eval.lines[i]
                                                              .isTotalKeyword
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: (eval.lines[i].value ?? 0) < 0
                                                      ? Color(
                                                          theme.editorNegativeText)
                                                      : ((eval.lines[i].isSubtotal ||
                                                              eval.lines[i]
                                                                  .isTotalKeyword)
                                                          ? Color(
                                                              theme.keypadMenuColor)
                                                          : (eval.lines[i]
                                                                  .isIntermediate
                                                              ? Color(theme
                                                                      .editorText)
                                                                  .withAlpha(160)
                                                              : Color(theme
                                                                  .editorText))),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.controller.currentVoiceMemos.isNotEmpty)
              _buildVoiceMemosStrip(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceMemosStrip(CalcThemeColors theme) {
    final memos = widget.controller.currentVoiceMemos;
    final voice = widget.controller.voiceService;
    return Container(
      key: const Key('voice_memos_strip'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: BoxDecoration(
        color: theme.isDark
            ? const Color(0xFF1C1C1E).withAlpha(220)
            : const Color(0xFFF5F5F8),
        border: Border(
          top: BorderSide(
            color: Color(theme.ruledLineColor).withAlpha(170),
            width: 0.8,
          ),
        ),
      ),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: memos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, idx) {
            final memo = memos[idx];
            final isPlayingThis =
                voice.isPlaying && voice.playingFilePath == memo.filePath;
            final playedSec = (voice.playbackPositionMs / 1000).round();
            final playedLabel =
                '${playedSec ~/ 60}:${(playedSec % 60).toString().padLeft(2, '0')}';

            return Container(
              padding: const EdgeInsets.only(left: 4, right: 2),
              decoration: BoxDecoration(
                color: isPlayingThis
                    ? Color(theme.keypadMenuColor)
                        .withAlpha(theme.isDark ? 45 : 28)
                    : (theme.isDark ? const Color(0xFF2C2C2E) : Colors.white),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isPlayingThis
                      ? Color(theme.keypadMenuColor)
                      : Color(theme.buttonBorder).withAlpha(180),
                  width: 0.9,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () async {
                      final res = await voice.togglePlayback(memo);
                      if (!res.ok && mounted) {
                        _showVoiceSnackBar(
                            res.errorMessage ?? 'Unable to play recording.');
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        isPlayingThis
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        size: 22,
                        color: isPlayingThis
                            ? theme.readableAccent
                            : const Color(0xFFFF3B30),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => _showVoiceMemoOptions(memo),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 4),
                      child: Text(
                        isPlayingThis
                            ? '${memo.title} • $playedLabel / ${memo.formattedDuration}'
                            : '${memo.title} • ${memo.formattedDuration}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(theme.editorText),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _showVoiceMemoOptions(memo),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: 16,
                        color: Color(theme.editorText).withAlpha(165),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNavigationDrawer(CalcThemeColors theme, AppSettings settings) {
    final drafts = widget.controller.drafts;
    final files = widget.controller.activeFiles;
    final drawerBg = Color(theme.sideMenuBg);
    final drawerText = Color(theme.sideMenuText);

    Widget item(IconData icon, String label, VoidCallback? onTap,
        {bool enabled = true}) {
      return ListTile(
        dense: true,
        enabled: enabled,
        leading: Icon(icon,
            color: enabled ? drawerText.withAlpha(200) : drawerText.withAlpha(80)),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            color: enabled ? drawerText : drawerText.withAlpha(80),
          ),
        ),
        onTap: enabled
            ? () {
                Navigator.of(context).pop();
                onTap?.call();
              }
            : null,
      );
    }

    return Drawer(
      backgroundColor: drawerBg,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: 130,
            color: Color(theme.sideMenuHeaderBg),
            padding: const EdgeInsets.fromLTRB(16, 40, 12, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFFF9F0A),
                        Color(0xFFFF6B00),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withAlpha(200),
                      width: 1.5,
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      '=',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Smart Calc',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Color(theme.sideMenuHeaderText),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    theme.isDark ? Icons.light_mode : Icons.dark_mode,
                    color: Color(theme.sideMenuHeaderText),
                  ),
                  tooltip: 'Switch Light/Dark theme',
                  onPressed: () {
                    final nextMode = theme.isDark
                        ? AppThemeMode.light
                        : AppThemeMode.dark;
                    widget.controller.updateSettings(
                      settings.copyWith(appThemeMode: nextMode),
                    );
                  },
                ),
              ],
            ),
          ),
          item(Icons.add, 'New File', () => widget.controller.newFile()),
          item(Icons.save_rounded, 'Save', _showSaveDialog),
          item(Icons.ios_share, 'Export', _showExportMenu),
          item(
            Icons.chat_rounded,
            'Share to WhatsApp',
            _shareCurrentNoteToWhatsApp,
            enabled: widget.controller.hasSaveableContent,
          ),
          const Divider(height: 1),
          item(
            Icons.undo,
            'Undo',
            () {
              final entry = widget.controller.undo(_editorCtrl.selection);
              if (entry != null) {
                _editorCtrl.value = TextEditingValue(
                  text: entry.text,
                  selection: entry.selection,
                );
              }
            },
            enabled: widget.controller.canUndo,
          ),
          item(
            Icons.redo,
            'Redo',
            () {
              final entry = widget.controller.redo(_editorCtrl.selection);
              if (entry != null) {
                _editorCtrl.value = TextEditingValue(
                  text: entry.text,
                  selection: entry.selection,
                );
              }
            },
            enabled: widget.controller.canRedo,
          ),
          item(
            Icons.format_indent_increase,
            'Format expression',
            () => widget.controller.formatCurrentExpression(),
          ),
          const Divider(height: 1),
          item(Icons.settings, 'Settings', _openSettingsScreen),
          item(Icons.help_outline, 'Online Help', _openHelpScreen),
          item(
            Icons.picture_in_picture_alt,
            'Floating Widget',
            () => widget.controller.toggleInAppFloatingWidget(),
          ),
          const Divider(height: 1),
          ListTile(
            dense: true,
            title: Text(
              'Drafts (${drafts.length})',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: drawerText,
              ),
            ),
            trailing: Icon(
              _draftsExpandedInDrawer ? Icons.expand_less : Icons.expand_more,
              color: drawerText,
            ),
            onTap: () => setState(
                () => _draftsExpandedInDrawer = !_draftsExpandedInDrawer),
          ),
          if (_draftsExpandedInDrawer)
            ...drafts.take(6).map(
                  (d) => ListTile(
                    dense: true,
                    leading: Icon(Icons.description_outlined,
                        size: 18, color: drawerText.withAlpha(180)),
                    title: Text(
                      d.previewTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: drawerText),
                    ),
                    trailing: IconButton(
                      icon: Icon(Icons.delete_outline,
                          size: 18, color: drawerText.withAlpha(160)),
                      onPressed: () => widget.controller.deleteDraft(d.id),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.controller.openDraft(d);
                    },
                  ),
                ),
          ListTile(
            dense: true,
            leading: Icon(Icons.folder_outlined, color: drawerText),
            title: Text(
              'Saved Files (${files.length})',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: drawerText,
              ),
            ),
            trailing: Icon(Icons.chevron_right, color: drawerText),
            onTap: () {
              Navigator.of(context).pop();
              _openFilesScreen();
            },
          ),
        ],
      ),
    );
  }
}

class _SheetLinesPainter extends CustomPainter {
  final List<double> lineTops;
  final List<double> lineHeights;
  final double singleLineHeight;
  final double sheetHeight;
  final int caretLine;
  final Color caretColor;
  final bool showRuledLine;
  final Color ruledColor;
  final double gutterWidth;

  const _SheetLinesPainter({
    required this.lineTops,
    required this.lineHeights,
    required this.singleLineHeight,
    required this.sheetHeight,
    required this.caretLine,
    required this.caretColor,
    required this.showRuledLine,
    required this.ruledColor,
    required this.gutterWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (caretLine >= 0 && caretLine < lineTops.length) {
      final paint = Paint()..color = caretColor;
      canvas.drawRect(
        Rect.fromLTWH(
          gutterWidth,
          lineTops[caretLine],
          size.width - gutterWidth,
          lineHeights[caretLine],
        ),
        paint,
      );
    }

    if (showRuledLine) {
      final linePaint = Paint()
        ..color = ruledColor
        ..strokeWidth = 0.8;
      for (int i = 0; i < lineTops.length; i++) {
        final y = lineTops[i] + lineHeights[i];
        canvas.drawLine(Offset(gutterWidth, y), Offset(size.width, y), linePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SheetLinesPainter old) =>
      old.caretLine != caretLine ||
      old.showRuledLine != showRuledLine ||
      old.singleLineHeight != singleLineHeight ||
      old.sheetHeight != sheetHeight ||
      old.caretColor != caretColor ||
      old.ruledColor != ruledColor ||
      !listEquals(old.lineHeights, lineHeights) ||
      !listEquals(old.lineTops, lineTops);
}
