import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../engine/calc_engine.dart';
import '../../engine/currency_converter.dart';
import '../../engine/unit_converter.dart';
import '../../models/app_settings.dart';
import '../../models/keypad_models.dart';
import '../../models/note_models.dart';
import '../../models/theme_presets.dart';
import '../../services/sound_haptic_service.dart';
import '../../services/voice_service.dart';
import '../../state/app_controller.dart';

class KeypadPanel extends StatefulWidget {
  final AppController controller;
  final CalcThemeColors theme;
  final bool showKeypad;
  final bool isTextKeyboardMode;
  final ValueChanged<KeypadAction> onAction;
  final ValueChanged<String> onInsertRaw;
  final VoidCallback onSwitchTo123;
  final VoidCallback onSwitchToAbc;
  final VoidCallback onToggleHideKeypad;
  final VoidCallback onTapTotal;
  final VoidCallback? onLongPressTotal;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final ValueChanged<String>? onSelectVoiceLocale;
  final VoidCallback onOpenCustomizeLists;
  final VoidCallback? onTapVoiceTyping;
  final VoidCallback? onTapRecordAudio;
  final VoidCallback? onCancelVoiceAction;

  const KeypadPanel({
    super.key,
    required this.controller,
    required this.theme,
    required this.showKeypad,
    required this.isTextKeyboardMode,
    required this.onAction,
    required this.onInsertRaw,
    required this.onSwitchTo123,
    required this.onSwitchToAbc,
    required this.onToggleHideKeypad,
    required this.onTapTotal,
    this.onLongPressTotal,
    this.onUndo,
    this.onRedo,
    this.onSelectVoiceLocale,
    required this.onOpenCustomizeLists,
    this.onTapVoiceTyping,
    this.onTapRecordAudio,
    this.onCancelVoiceAction,
  });

  @override
  State<KeypadPanel> createState() => _KeypadPanelState();
}

class _KeypadPanelState extends State<KeypadPanel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Unit converter pad state
  UnitCategory _unitCategory = UnitCategory.length;
  final TextEditingController _unitInputCtrl =
      TextEditingController(text: '100');
  CalcUnitDef? _selectedFromUnit;

  // Currency converter pad state
  final TextEditingController _currInputCtrl =
      TextEditingController(text: '100');
  String _selectedCurrencyCode = 'USD';
  bool _refreshingRates = false;

  // User lists pad state
  int _selectedUserListIdx = 0;

  // Built-in ABC QWERTY pad (shown automatically in ABC mode when system IME is unavailable)
  bool _abcShift = false;
  bool _abcSymbols = false;
  bool _showInAppAbcPad = false;
  Timer? _imeCheckTimer;

  @override
  void initState() {
    super.initState();
    _selectedFromUnit = UnitConverterEngine.unitsForCategory(_unitCategory)
        .firstWhere((u) => u.fnName == 'km',
            orElse: () => UnitConverterEngine.unitsForCategory(_unitCategory).first);
  }

  double _rawSystemImeBottom(BuildContext ctx) {
    final view = View.maybeOf(ctx);
    if (view == null) return 0;
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  @override
  void didUpdateWidget(covariant KeypadPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isTextKeyboardMode && !oldWidget.isTextKeyboardMode) {
      _imeCheckTimer?.cancel();
      _imeCheckTimer = Timer(const Duration(milliseconds: 350), () {
        if (!mounted || !widget.isTextKeyboardMode) return;
        if (_rawSystemImeBottom(context) < 60 && !_showInAppAbcPad) {
          setState(() => _showInAppAbcPad = true);
        }
      });
    } else if (!widget.isTextKeyboardMode && oldWidget.isTextKeyboardMode) {
      _imeCheckTimer?.cancel();
      if (_showInAppAbcPad) {
        setState(() => _showInAppAbcPad = false);
      }
    }
  }

  @override
  void dispose() {
    _imeCheckTimer?.cancel();
    _pageController.dispose();
    _unitInputCtrl.dispose();
    _currInputCtrl.dispose();
    super.dispose();
  }

  double get _btnFontSize {
    switch (widget.controller.settings.buttonTextSize) {
      case KeypadButtonSize.small:
        return 14;
      case KeypadButtonSize.medium:
        return 18;
      case KeypadButtonSize.large:
        return 22;
    }
  }

  double get _menuIconSize {
    switch (widget.controller.settings.keypadMenuSize) {
      case KeypadButtonSize.small:
        return 18;
      case KeypadButtonSize.medium:
        return 22;
      case KeypadButtonSize.large:
        return 26;
    }
  }

  Future<void> _handleAction(KeypadAction action) async {
    unawaited(SoundHapticService.triggerKeyFeedback(widget.controller.settings));

    if (action.type == KeypadActionType.insertFunction &&
        widget.controller.settings.usePopupKeypad) {
      if (!mounted) return;
      final inserted = await _showFunctionParameterDialog(action.insertValue);
      if (inserted != null) {
        widget.onInsertRaw(inserted);
      }
      return;
    }
    widget.onAction(action);
  }

  Future<String?> _showFunctionParameterDialog(String fnName) async {
    UserFunction? customFn;
    for (final f in widget.controller.userFunctions) {
      if (f.name.toLowerCase() == fnName.toLowerCase()) {
        customFn = f;
        break;
      }
    }

    final sig = customFn != null
        ? customFn.signature
        : (CalcEngine.functionSignatures[fnName] ?? '$fnName(x)');
    final desc = customFn != null
        ? '${customFn.description}\n${customFn.parameters.map((p) => '${p.name}: ${p.description}').join('\n')}'
        : (CalcEngine.functionHelpDescriptions[fnName] ?? '');

    final argCtrl = TextEditingController();
    final isMultiParam = sig.contains(',');

    return showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDlgState) {
          final currentText = argCtrl.text;
          final commaCount = ','.allMatches(currentText).length;

          // Highlight active parameter in red matching function_pad.png
          final openIdx = sig.indexOf('(');
          final closeIdx = sig.lastIndexOf(')');
          List<InlineSpan> sigSpans = [TextSpan(text: sig)];
          if (openIdx != -1 && closeIdx > openIdx) {
            final prefix = sig.substring(0, openIdx + 1);
            final paramsStr = sig.substring(openIdx + 1, closeIdx);
            final params = paramsStr.split(',');
            final activeIdx = commaCount.clamp(0, params.length - 1);
            sigSpans = [
              TextSpan(text: prefix),
              for (int i = 0; i < params.length; i++) ...[
                TextSpan(
                  text: params[i],
                  style: TextStyle(
                    color: i == activeIdx ? Colors.red.shade700 : null,
                  ),
                ),
                if (i < params.length - 1) const TextSpan(text: ','),
              ],
              TextSpan(text: sig.substring(closeIdx)),
            ];
          }

          void appendChar(String s) {
            setDlgState(() {
              argCtrl.text = argCtrl.text + s;
            });
          }

          void backspaceChar() {
            if (argCtrl.text.isNotEmpty) {
              setDlgState(() {
                argCtrl.text =
                    argCtrl.text.substring(0, argCtrl.text.length - 1);
              });
            }
          }

          Widget padBtn(String label, VoidCallback onTap, {Color? textColor}) {
            return Expanded(
              child: InkWell(
                onTap: () {
                  SoundHapticService.triggerKeyFeedback(
                      widget.controller.settings);
                  onTap();
                },
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300, width: 0.5),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: textColor ?? Colors.black87,
                    ),
                  ),
                ),
              ),
            );
          }

          return Dialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            children: sigSpans,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.help, color: Colors.black54),
                        tooltip: 'Function help',
                        onPressed: () {
                          showDialog(
                            context: ctx,
                            builder: (helpCtx) => AlertDialog(
                              title: Text(sig),
                              content: Text(desc.trim().isEmpty
                                  ? 'Enter arguments for $fnName'
                                  : desc.trim()),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(helpCtx).pop(),
                                  child: const Text('OK'),
                                )
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: argCtrl,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 18, color: Colors.black87),
                    decoration: InputDecoration(
                      isDense: true,
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                            color: Color(widget.theme.keypadMenuColor),
                            width: 1.5),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                            color: Color(widget.theme.keypadMenuColor),
                            width: 2),
                      ),
                    ),
                    onChanged: (_) => setDlgState(() {}),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  padBtn('7', () => appendChar('7')),
                  padBtn('8', () => appendChar('8')),
                  padBtn('9', () => appendChar('9')),
                  padBtn('⌫', backspaceChar),
                ]),
                Row(children: [
                  padBtn('4', () => appendChar('4')),
                  padBtn('5', () => appendChar('5')),
                  padBtn('6', () => appendChar('6')),
                  padBtn('-', () => appendChar('-')),
                ]),
                Row(children: [
                  padBtn('1', () => appendChar('1')),
                  padBtn('2', () => appendChar('2')),
                  padBtn('3', () => appendChar('3')),
                  padBtn('Cancel', () => Navigator.of(ctx).pop()),
                ]),
                Row(children: [
                  padBtn('0', () => appendChar('0')),
                  padBtn(
                      isMultiParam ? ',' : widget.controller.settings.lineRefSymbol,
                      () => appendChar(isMultiParam
                          ? ', '
                          : widget.controller.settings.lineRefSymbol)),
                  padBtn('.', () => appendChar('.')),
                  padBtn('OK', () {
                    Navigator.of(ctx).pop('$fnName(${argCtrl.text})');
                  }, textColor: Color(widget.theme.keypadMenuColor)),
                ]),
              ],
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final theme = widget.theme;
    final pages = widget.controller.enabledKeypads;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    final isTablet = switch (settings.tabletLayoutMode) {
      TabletLayoutMode.tablet => true,
      TabletLayoutMode.phone => false,
      TabletLayoutMode.auto => screenWidth >= 600,
    };

    final keypadHeight = settings.fitHeightToSoftKeyboard
        ? (screenHeight * 0.39).clamp(220.0, 320.0)
        : (screenHeight * (settings.keypadHeightPercent / 100.0))
            .clamp(180.0, screenHeight * 0.65);

    final totalStr = widget.controller.evalResult.formattedTotal;
    final totalNeg = widget.controller.evalResult.total < 0;
    final systemImeVisible = _rawSystemImeBottom(context) >= 60;
    final showAbcFallback =
        widget.isTextKeyboardMode && _showInAppAbcPad && !systemImeVisible;
    final voice = widget.controller.voiceService;
    final isListening = voice.isListening;
    final isRecording = voice.isRecording;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isListening || isRecording)
          Container(
            width: double.infinity,
            color: Color(theme.frameColor),
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isRecording
                    ? const Color(0xFFFF3B30).withAlpha(theme.isDark ? 42 : 24)
                    : Color(theme.keypadMenuColor)
                        .withAlpha(theme.isDark ? 40 : 24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isRecording
                      ? const Color(0xFFFF3B30).withAlpha(130)
                      : Color(theme.keypadMenuColor).withAlpha(120),
                  width: 0.9,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isRecording
                        ? Icons.fiber_manual_record_rounded
                        : Icons.mic_rounded,
                    size: 16,
                    color: isRecording
                        ? const Color(0xFFFF3B30)
                        : theme.readableAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isRecording
                          ? 'Recording voice note • ${voice.formattedRecordingElapsed}'
                          : (voice.partialText.isNotEmpty
                              ? voice.partialText
                              : 'Listening... speak calculation or note'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(theme.editorText),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (!isRecording) ...[
                    PopupMenuButton<String>(
                      key: const Key('voice_lang_chip'),
                      tooltip: 'Switch voice language',
                      initialValue: widget.controller.settings.voiceLocaleId,
                      onSelected: (loc) =>
                          widget.onSelectVoiceLocale?.call(loc),
                      itemBuilder: (_) => [
                        for (final opt in VoiceLocaleOption.curated)
                          PopupMenuItem(
                            value: opt.localeId,
                            child: Row(
                              children: [
                                Expanded(child: Text(opt.label)),
                                Text(
                                  opt.shortCode,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Color(theme.keypadMenuColor)
                              .withAlpha(theme.isDark ? 65 : 34),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Color(theme.keypadMenuColor).withAlpha(110),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.translate_rounded,
                              size: 12,
                              color: theme.readableAccent,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              VoiceLocaleOption.byLocaleId(
                                widget.controller.settings.voiceLocaleId,
                              ).shortCode,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: theme.readableAccent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  InkWell(
                    onTap: widget.onCancelVoiceAction,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(theme.buttonText).withAlpha(190),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: isRecording
                        ? widget.onTapRecordAudio
                        : widget.onTapVoiceTyping,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isRecording
                            ? const Color(0xFFFF3B30)
                            : Color(theme.keypadMenuColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isRecording ? 'Save' : 'Done',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Premium iOS Segmented Mode Strip (123 | ABC | Hide | Undo | Redo | Mic | Record | Bold | Total)
        Container(
          height: 46,
          color: Color(theme.frameColor),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: theme.isDark
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFE3E3EA),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: widget.onSwitchTo123,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: !widget.isTextKeyboardMode
                                    ? BoxDecoration(
                                        color: theme.isDark
                                            ? const Color(0xFF3A3A3E)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(8.5),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withAlpha(22),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      )
                                    : null,
                                child: Text(
                                  '123',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: !widget.isTextKeyboardMode
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: !widget.isTextKeyboardMode
                                        ? Color(theme.keypadMenuColor)
                                        : Color(theme.buttonText).withAlpha(180),
                                  ),
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                widget.onSwitchToAbc();
                                if (!systemImeVisible && !_showInAppAbcPad) {
                                  _imeCheckTimer?.cancel();
                                  _imeCheckTimer = Timer(
                                      const Duration(milliseconds: 350), () {
                                    if (!mounted ||
                                        !widget.isTextKeyboardMode) {
                                      return;
                                    }
                                    if (_rawSystemImeBottom(context) < 60) {
                                      setState(() => _showInAppAbcPad = true);
                                    }
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: widget.isTextKeyboardMode
                                    ? BoxDecoration(
                                        color: theme.isDark
                                            ? const Color(0xFF3A3A3E)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(8.5),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withAlpha(22),
                                            blurRadius: 4,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      )
                                    : null,
                                child: Text(
                                  'ABC',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: widget.isTextKeyboardMode
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: widget.isTextKeyboardMode
                                        ? Color(theme.keypadMenuColor)
                                        : Color(theme.buttonText).withAlpha(180),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: widget.isTextKeyboardMode
                            ? () => setState(
                                () => _showInAppAbcPad = !_showInAppAbcPad)
                            : widget.onToggleHideKeypad,
                        onLongPress: () => _showQuickPageJumpMenu(pages),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 5),
                          decoration: BoxDecoration(
                            color: theme.isDark
                                ? const Color(0xFF1C1C1E)
                                : const Color(0xFFE3E3EA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            (widget.isTextKeyboardMode
                                    ? (showAbcFallback || systemImeVisible)
                                    : widget.showKeypad)
                                ? Icons.keyboard_hide
                                : Icons.keyboard_alt_outlined,
                            size: _menuIconSize - 3,
                            color: Color(theme.keypadMenuColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'Undo',
                        child: InkWell(
                          key: const Key('toolbar_undo_btn'),
                          onTap: widget.controller.canUndo
                              ? () {
                                  unawaited(SoundHapticService.triggerKeyFeedback(
                                      widget.controller.settings));
                                  widget.onUndo?.call();
                                }
                              : null,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 5),
                            decoration: BoxDecoration(
                              color: theme.isDark
                                  ? const Color(0xFF1C1C1E)
                                  : const Color(0xFFE3E3EA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.undo_rounded,
                              size: _menuIconSize - 3,
                              color: widget.controller.canUndo
                                  ? Color(theme.buttonText)
                                  : Color(theme.buttonText).withAlpha(75),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Tooltip(
                        message: 'Redo',
                        child: InkWell(
                          key: const Key('toolbar_redo_btn'),
                          onTap: widget.controller.canRedo
                              ? () {
                                  unawaited(SoundHapticService.triggerKeyFeedback(
                                      widget.controller.settings));
                                  widget.onRedo?.call();
                                }
                              : null,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 5),
                            decoration: BoxDecoration(
                              color: theme.isDark
                                  ? const Color(0xFF1C1C1E)
                                  : const Color(0xFFE3E3EA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.redo_rounded,
                              size: _menuIconSize - 3,
                              color: widget.controller.canRedo
                                  ? Color(theme.buttonText)
                                  : Color(theme.buttonText).withAlpha(75),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message:
                            isListening ? 'Stop voice typing' : 'Voice Typing',
                        child: InkWell(
                          key: const Key('voice_typing_button'),
                          onTap: widget.onTapVoiceTyping,
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 5),
                            decoration: BoxDecoration(
                              color: isListening
                                  ? Color(theme.keypadMenuColor)
                                  : (theme.isDark
                                      ? const Color(0xFF1C1C1E)
                                      : const Color(0xFFE3E3EA)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              isListening
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              size: _menuIconSize - 3,
                              color: isListening
                                  ? Colors.white
                                  : theme.readableAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: isRecording
                            ? 'Stop & save voice recording'
                            : 'Record voice note',
                        child: InkWell(
                          key: const Key('voice_record_button'),
                          onTap: widget.onTapRecordAudio,
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 5),
                            decoration: BoxDecoration(
                              color: isRecording
                                  ? const Color(0xFFFF3B30)
                                  : (theme.isDark
                                      ? const Color(0xFF1C1C1E)
                                      : const Color(0xFFE3E3EA)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              isRecording
                                  ? Icons.stop_rounded
                                  : Icons.fiber_manual_record_rounded,
                              size: _menuIconSize - 3,
                              color: isRecording
                                  ? Colors.white
                                  : const Color(0xFFFF3B30),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Builder(
                        builder: (_) {
                          final isBold =
                              widget.controller.settings.boldEditorText;
                          return Tooltip(
                            message: isBold
                                ? 'Bold text on (tap for normal)'
                                : 'Bold text while typing',
                            child: InkWell(
                              key: const Key('bold_text_toggle_btn'),
                              onTap: () {
                                unawaited(SoundHapticService.triggerKeyFeedback(
                                    widget.controller.settings));
                                widget.controller.updateSettings(
                                  widget.controller.settings
                                      .copyWith(boldEditorText: !isBold),
                                );
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isBold
                                      ? Color(theme.keypadMenuColor)
                                      : (theme.isDark
                                          ? const Color(0xFF1C1C1E)
                                          : const Color(0xFFE3E3EA)),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'B',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w900,
                                    color: isBold
                                        ? Colors.white
                                        : Color(theme.buttonText)
                                            .withAlpha(210),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      key: const Key('toolbar_total_pill'),
                      onTap: widget.onTapTotal,
                      onLongPress: widget.onLongPressTotal,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: (totalNeg
                                  ? Color(theme.editorNegativeText)
                                  : Color(theme.keypadMenuColor))
                              .withAlpha(theme.isDark ? 36 : 24),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: (totalNeg
                                    ? Color(theme.editorNegativeText)
                                    : Color(theme.keypadMenuColor))
                                .withAlpha(90),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Total: $totalStr',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: settings.totalTextSize - 0.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: totalNeg
                                ? Color(theme.editorNegativeText)
                                : (theme.isDark
                                    ? Color(theme.keypadMenuColor)
                                    : Color(theme.editorText)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showAbcFallback)
          _buildAbcQwertyPad(keypadHeight, theme)
        else if (widget.showKeypad && pages.isNotEmpty)
          Container(
            height: keypadHeight,
            color: Color(theme.frameColor),
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: isTablet ? _tabletPageCount(pages) : pages.length,
                    onPageChanged: (idx) => setState(() => _currentPage = idx),
                    itemBuilder: (ctx, idx) {
                      if (isTablet) {
                        return _buildTabletPage(idx, pages, settings, theme);
                      }
                      return _buildPhonePage(pages[idx], settings, theme);
                    },
                  ),
                ),
                // Pagination dots
                Container(
                  height: 18,
                  color: Color(theme.frameColor),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      isTablet ? _tabletPageCount(pages) : pages.length,
                      (i) {
                        final active = i == _currentPage;
                        return GestureDetector(
                          onTap: () => _pageController.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOut,
                          ),
                          child: Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active
                                  ? Color(theme.keypadMenuColor)
                                  : Colors.grey.shade400,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAbcQwertyPad(double keypadHeight, CalcThemeColors theme) {
    Widget charKey(String ch, {int flex = 10}) {
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.all(2.8),
          child: Material(
            color: Color(theme.buttonBg),
            borderRadius: BorderRadius.circular(10),
            elevation: theme.isDark ? 0 : 1,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                SoundHapticService.triggerKeyFeedback(
                    widget.controller.settings);
                widget.onInsertRaw(ch);
                if (_abcShift && RegExp(r'^[A-Z]$').hasMatch(ch)) {
                  setState(() => _abcShift = false);
                }
              },
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: Color(theme.buttonBorder).withAlpha(150),
                      width: 0.6),
                ),
                child: Text(
                  ch,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: Color(theme.buttonText),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget actionKey({
      required Widget child,
      required VoidCallback onTap,
      int flex = 14,
      bool active = false,
    }) {
      final activeBg = theme.presetName.startsWith('iOS')
          ? const Color(0xFFFF9F0A)
          : Color(theme.keypadMenuColor);
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.all(2.8),
          child: Material(
            color: active ? activeBg : Color(theme.secondaryButtonBg),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                SoundHapticService.triggerKeyFeedback(
                    widget.controller.settings);
                onTap();
              },
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: active
                      ? null
                      : Border.all(
                          color: Color(theme.buttonBorder).withAlpha(140),
                          width: 0.6),
                ),
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    final r1 = _abcSymbols
        ? ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']
        : ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
    final r2 = _abcSymbols
        ? ['@', '#', r'$', '%', '&', '-', '+', '(', ')', '/']
        : ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
    final r3 = _abcSymbols
        ? ['*', '"', "'", ':', ';', '!', '?', '_']
        : ['z', 'x', 'c', 'v', 'b', 'n', 'm'];

    String fmt(String k) =>
        (!_abcSymbols && _abcShift) ? k.toUpperCase() : k;

    return Container(
      height: keypadHeight,
      color: Color(theme.frameColor),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: r1.map((k) => charKey(fmt(k))).toList(),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: _abcSymbols ? 0 : 12),
              child: Row(
                children: r2.map((k) => charKey(fmt(k))).toList(),
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                if (!_abcSymbols)
                  actionKey(
                    flex: 14,
                    active: _abcShift,
                    onTap: () => setState(() => _abcShift = !_abcShift),
                    child: Icon(
                      Icons.arrow_upward,
                      size: 19,
                      color: _abcShift
                          ? Colors.white
                          : Color(theme.buttonText),
                    ),
                  )
                else
                  actionKey(
                    flex: 12,
                    onTap: () => setState(() => _abcSymbols = false),
                    child: Text(
                      'ABC',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(theme.buttonText),
                      ),
                    ),
                  ),
                ...r3.map((k) => charKey(fmt(k), flex: 10)),
                actionKey(
                  flex: 14,
                  onTap: () => _handleAction(KeypadActionCatalog.aBackspace),
                  child: Icon(
                    Icons.backspace_outlined,
                    size: 19,
                    color: Color(theme.buttonText),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                actionKey(
                  flex: 15,
                  active: _abcSymbols,
                  onTap: () => setState(() => _abcSymbols = !_abcSymbols),
                  child: Text(
                    _abcSymbols ? 'ABC' : '?123',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _abcSymbols
                          ? Colors.white
                          : Color(theme.buttonText),
                    ),
                  ),
                ),
                charKey(',', flex: 10),
                charKey(_abcSymbols ? '=' : r'$', flex: 10),
                actionKey(
                  flex: 35,
                  onTap: () => widget.onInsertRaw(' '),
                  child: Text(
                    'space',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(theme.buttonText).withAlpha(190),
                    ),
                  ),
                ),
                charKey('.', flex: 10),
                charKey(':', flex: 10),
                actionKey(
                  flex: 16,
                  active: true,
                  onTap: () => _handleAction(KeypadActionCatalog.aEnter),
                  child: const Icon(
                    Icons.keyboard_return,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showQuickPageJumpMenu(List<KeypadPageConfig> pages) {
    if (pages.isEmpty) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView.builder(
        shrinkWrap: true,
        itemCount: pages.length,
        itemBuilder: (_, i) => ListTile(
          leading: const Icon(Icons.dialpad),
          title: Text(pages[i].name),
          onTap: () {
            Navigator.of(ctx).pop();
            if (!widget.showKeypad) widget.onToggleHideKeypad();
            _pageController.jumpToPage(i);
            setState(() => _currentPage = i);
          },
        ),
      ),
    );
  }

  int _tabletPageCount(List<KeypadPageConfig> pages) {
    final extraPads = pages.where((p) =>
        p.kind == BuiltInPadKind.unitConverter ||
        p.kind == BuiltInPadKind.currencyConverter ||
        p.kind == BuiltInPadKind.userLists ||
        p.kind == BuiltInPadKind.custom);
    return 1 + extraPads.length;
  }

  Widget _buildTabletPage(int idx, List<KeypadPageConfig> pages,
      AppSettings settings, CalcThemeColors theme) {
    if (idx == 0) {
      return _buildTabletScientificGrid(settings, theme);
    }
    final extras = pages
        .where((p) =>
            p.kind == BuiltInPadKind.unitConverter ||
            p.kind == BuiltInPadKind.currencyConverter ||
            p.kind == BuiltInPadKind.userLists ||
            p.kind == BuiltInPadKind.custom)
        .toList();
    return _buildPhonePage(extras[idx - 1], settings, theme);
  }

  Widget _buildPhonePage(
    KeypadPageConfig page,
    AppSettings settings,
    CalcThemeColors theme,
  ) {
    switch (page.kind) {
      case BuiltInPadKind.unitConverter:
        return _buildUnitConverterPad(theme);
      case BuiltInPadKind.currencyConverter:
        return _buildCurrencyConverterPad(theme);
      case BuiltInPadKind.userLists:
        return _buildUserListsPad(theme);
      case BuiltInPadKind.numeric:
      case BuiltInPadKind.mathematical:
      case BuiltInPadKind.bitwise:
      case BuiltInPadKind.custom:
        var cells = List<KeypadCell>.from(page.cells);
        // Apply calculator vs phone arrangement for numeric keypad
        if (page.kind == BuiltInPadKind.numeric &&
            settings.keyArrangement == KeyArrangement.phone &&
            cells.length >= 15) {
          final r0 = [cells[0], cells[1], cells[2]];
          final r2 = [cells[10], cells[11], cells[12]];
          cells[0] = r2[0];
          cells[1] = r2[1];
          cells[2] = r2[2];
          cells[10] = r0[0];
          cells[11] = r0[1];
          cells[12] = r0[2];
        }
        return _buildGridKeypad(
          cells: cells,
          cols: 5,
          primaryCols: page.primaryColumns,
          settings: settings,
          theme: theme,
        );
    }
  }

  Widget _buildTabletScientificGrid(
      AppSettings settings, CalcThemeColors theme) {
    final c = KeypadActionCatalog.a7;
    // 10 columns x 4 rows matching Play Store Screenshots 5 & 6
    final cells = <KeypadCell>[
      // Row 1
      KeypadCell(main: c),
      const KeypadCell(main: KeypadActionCatalog.a8),
      const KeypadCell(main: KeypadActionCatalog.a9),
      const KeypadCell(
          main: KeypadActionCatalog.aSin,
          sub1: KeypadActionCatalog.aAsin,
          sub2: KeypadActionCatalog.aSinh),
      const KeypadCell(
          main: KeypadActionCatalog.aCos,
          sub1: KeypadActionCatalog.aAcos,
          sub2: KeypadActionCatalog.aCosh),
      const KeypadCell(
          main: KeypadActionCatalog.aTan,
          sub1: KeypadActionCatalog.aAtan,
          sub2: KeypadActionCatalog.aTanh),
      const KeypadCell(
          main: KeypadActionCatalog.aAnd,
          sub1: KeypadActionCatalog.aShl,
          sub2: KeypadActionCatalog.aShr),
      const KeypadCell(main: KeypadActionCatalog.aOr),
      const KeypadCell(
          main: KeypadActionCatalog.aBackspace,
          sub1: KeypadActionCatalog.aClearAll,
          sub2: KeypadActionCatalog.aClearLine),
      const KeypadCell(
          main: KeypadActionCatalog.aEnter,
          sub1: KeypadActionCatalog.aLineRef,
          sub2: KeypadActionCatalog.aEq),
      // Row 2
      const KeypadCell(
          main: KeypadActionCatalog.a4, sub1: KeypadActionCatalog.aHexD),
      const KeypadCell(
          main: KeypadActionCatalog.a5, sub1: KeypadActionCatalog.aHexE),
      const KeypadCell(
          main: KeypadActionCatalog.a6, sub1: KeypadActionCatalog.aHexF),
      const KeypadCell(
          main: KeypadActionCatalog.aLog,
          sub1: KeypadActionCatalog.aLog2,
          sub2: KeypadActionCatalog.aLn),
      const KeypadCell(main: KeypadActionCatalog.aExp),
      const KeypadCell(main: KeypadActionCatalog.aAbs),
      const KeypadCell(main: KeypadActionCatalog.aXor),
      const KeypadCell(main: KeypadActionCatalog.aNot),
      const KeypadCell(
          main: KeypadActionCatalog.aMul,
          sub1: KeypadActionCatalog.aLParen,
          sub2: KeypadActionCatalog.aRParen),
      const KeypadCell(
          main: KeypadActionCatalog.aDiv,
          sub1: KeypadActionCatalog.aPercent,
          sub2: KeypadActionCatalog.aMod),
      // Row 3
      const KeypadCell(
          main: KeypadActionCatalog.a1, sub1: KeypadActionCatalog.aHexA),
      const KeypadCell(
          main: KeypadActionCatalog.a2, sub1: KeypadActionCatalog.aHexB),
      const KeypadCell(
          main: KeypadActionCatalog.a3, sub1: KeypadActionCatalog.aHexC),
      const KeypadCell(
          main: KeypadActionCatalog.aRound, sub1: KeypadActionCatalog.aRhup),
      const KeypadCell(
          main: KeypadActionCatalog.aCeil, sub1: KeypadActionCatalog.aRup),
      const KeypadCell(
          main: KeypadActionCatalog.aFloor, sub1: KeypadActionCatalog.aRdown),
      const KeypadCell(
          main: KeypadActionCatalog.a0x,
          sub1: KeypadActionCatalog.a0b,
          sub2: KeypadActionCatalog.a0o),
      const KeypadCell(
          main: KeypadActionCatalog.aFact,
          sub1: KeypadActionCatalog.aNpr,
          sub2: KeypadActionCatalog.aNcr),
      const KeypadCell(
          main: KeypadActionCatalog.aPlus,
          sub1: KeypadActionCatalog.aSubtotal),
      const KeypadCell(main: KeypadActionCatalog.aMinus),
      // Row 4
      const KeypadCell(
          main: KeypadActionCatalog.a0,
          sub1: KeypadActionCatalog.a00,
          sub2: KeypadActionCatalog.a000),
      const KeypadCell(main: KeypadActionCatalog.aPi),
      const KeypadCell(
          main: KeypadActionCatalog.aDot, sub1: KeypadActionCatalog.aComma),
      const KeypadCell(
          main: KeypadActionCatalog.aSqrt, sub1: KeypadActionCatalog.aCbrt),
      const KeypadCell(
          main: KeypadActionCatalog.aMax,
          sub1: KeypadActionCatalog.aMin,
          sub2: KeypadActionCatalog.aMedian),
      const KeypadCell(
          main: KeypadActionCatalog.aSum,
          sub1: KeypadActionCatalog.aAvg,
          sub2: KeypadActionCatalog.aVar),
      const KeypadCell(
          main: KeypadActionCatalog.aPow,
          sub1: KeypadActionCatalog.aPow2,
          sub2: KeypadActionCatalog.aPow3),
      const KeypadCell(
          main: KeypadActionCatalog.aSpace,
          sub1: KeypadActionCatalog.aLineRef),
      const KeypadCell(
          main: KeypadActionCatalog.aMoveLeft,
          sub1: KeypadActionCatalog.aLineStart,
          sub2: KeypadActionCatalog.aSelStart),
      const KeypadCell(
          main: KeypadActionCatalog.aMoveRight,
          sub1: KeypadActionCatalog.aLineEnd,
          sub2: KeypadActionCatalog.aSelEnd),
    ];
    return _buildGridKeypad(
      cells: cells,
      cols: 10,
      primaryCols: 6,
      settings: settings,
      theme: theme,
    );
  }

  Widget _buildGridKeypad({
    required List<KeypadCell> cells,
    required int cols,
    required int primaryCols,
    required AppSettings settings,
    required CalcThemeColors theme,
  }) {
    final rows = (cells.length / cols).ceil();
    final pillRadius = cols > 5 ? 14.0 : 22.0;
    final cellPad = cols > 5 ? 2.5 : 4.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(
        children: List.generate(rows, (r) {
          return Expanded(
            child: Row(
              children: List.generate(cols, (c) {
                final idx = r * cols + c;
                final cell =
                    idx < cells.length ? cells[idx] : const KeypadCell();
                final isPrimary = c < primaryCols;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(cellPad),
                    child: _KeypadCellButton(
                      cell: cell,
                      isPrimary: isPrimary,
                      borderRadius: pillRadius,
                      settings: settings,
                      theme: theme,
                      fontSize: _btnFontSize,
                      onTrigger: _handleAction,
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildUnitConverterPad(CalcThemeColors theme) {
    final categories = UnitCategory.values;
    final units = UnitConverterEngine.unitsForCategory(_unitCategory);
    final fromUnit = (_selectedFromUnit != null &&
            _selectedFromUnit!.category == _unitCategory)
        ? _selectedFromUnit!
        : units.first;

    final inputVal = double.tryParse(_unitInputCtrl.text.trim()) ?? 0.0;
    final cardBg = Color(theme.editorBg);
    final textColor = Color(theme.editorText);

    IconData categoryIcon(UnitCategory c) => switch (c) {
          UnitCategory.length => Icons.straighten,
          UnitCategory.area => Icons.grid_view,
          UnitCategory.volume => Icons.view_in_ar,
          UnitCategory.mass => Icons.fitness_center,
          UnitCategory.temperature => Icons.thermostat,
          UnitCategory.time => Icons.access_time,
          UnitCategory.speed => Icons.speed,
          UnitCategory.fuel => Icons.local_gas_station,
          UnitCategory.pressure => Icons.compress,
          UnitCategory.work => Icons.bolt,
        };

    return Container(
      color: cardBg,
      child: Column(
        children: [
          // Horizontal category tab strip matching unit_converter.png
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              itemBuilder: (_, i) {
                final cat = categories[i];
                final selected = cat == _unitCategory;
                return InkWell(
                  onTap: () {
                    SoundHapticService.triggerKeyFeedback(
                        widget.controller.settings);
                    setState(() {
                      _unitCategory = cat;
                      _selectedFromUnit =
                          UnitConverterEngine.unitsForCategory(cat).first;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: selected
                              ? Color(theme.keypadMenuColor)
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(categoryIcon(cat),
                            size: 18,
                            color: selected
                                ? Color(theme.keypadMenuColor)
                                : textColor),
                        const SizedBox(height: 2),
                        Text(
                          UnitConverterEngine.categoryLabel(cat),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: selected
                                ? Color(theme.keypadMenuColor)
                                : textColor,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          // Input row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _unitInputCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true, signed: true),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 16, color: textColor),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 6),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<CalcUnitDef>(
                    value: fromUnit,
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: cardBg,
                    style: TextStyle(fontSize: 15, color: textColor),
                    items: units
                        .map((u) => DropdownMenuItem(
                              value: u,
                              child: Text('${u.symbol} (${u.description})',
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (u) {
                      if (u != null) setState(() => _selectedFromUnit = u);
                    },
                  ),
                ),
              ],
            ),
          ),
          // Converted list
          Expanded(
            child: ListView.separated(
              itemCount: units.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final target = units[i];
                final converted = UnitConverterEngine.convertDef(
                        inputVal, fromUnit, target) ??
                    0.0;
                final formatted = CalcEngine.formatNumber(
                    converted, widget.controller.settings);
                return SizedBox(
                  height: 40,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatted,
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 15, color: textColor),
                          ),
                        ),
                        const SizedBox(width: 14),
                        SizedBox(
                          width: 82,
                          child: Text(
                            target.symbol,
                            style: TextStyle(fontSize: 14, color: textColor),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.assignment_outlined,
                              size: 19, color: textColor),
                          tooltip: 'Paste converted value',
                          onPressed: () {
                            SoundHapticService.triggerKeyFeedback(
                                widget.controller.settings);
                            widget.onInsertRaw(
                                formatted.replaceAll(',', '').replaceAll('\u2009', ''));
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.functions, size: 19, color: textColor),
                          tooltip: 'Insert conversion expression',
                          onPressed: () {
                            SoundHapticService.triggerKeyFeedback(
                                widget.controller.settings);
                            widget.onInsertRaw(
                                '${_unitInputCtrl.text.trim()} ${fromUnit.fnName} to ${target.fnName}');
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyConverterPad(CalcThemeColors theme) {
    final currEngine = widget.controller.currencyEngine;
    final allCurrencies = CurrencyConverterEngine.defaultCurrencies;
    final fromInfo = allCurrencies.firstWhere(
      (c) => c.code == _selectedCurrencyCode,
      orElse: () => allCurrencies.first,
    );
    final inputVal = double.tryParse(_currInputCtrl.text.trim()) ?? 0.0;
    final cardBg = Color(theme.editorBg);
    final textColor = Color(theme.editorText);

    final updatedText = currEngine.lastUpdated != null
        ? DateFormat('MMM d, yyyy h:mm a').format(currEngine.lastUpdated!)
        : 'Offline cached rates';

    return Container(
      color: cardBg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _currInputCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 16, color: textColor),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 6),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    onTap: () => _pickCurrency(allCurrencies),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade400),
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(kIsWeb ? fromInfo.code : fromInfo.flag,
                              style: TextStyle(
                                fontSize: kIsWeb ? 13 : 18,
                                fontWeight:
                                    kIsWeb ? FontWeight.w700 : FontWeight.w400,
                              )),
                          if (!kIsWeb) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                fromInfo.code,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: textColor),
                              ),
                            ),
                          ] else
                            const Spacer(),
                          Icon(Icons.arrow_drop_down, color: textColor),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: allCurrencies.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final target = allCurrencies[i];
                final converted = currEngine.convert(
                        inputVal, fromInfo.code, target.code) ??
                    0.0;
                final formatted = CalcEngine.formatNumber(
                    converted, widget.controller.settings);
                return SizedBox(
                  height: 40,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatted,
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 15, color: textColor),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (!kIsWeb) ...[
                          Text(target.flag,
                              style: const TextStyle(fontSize: 17)),
                          const SizedBox(width: 6),
                        ],
                        SizedBox(
                          width: 48,
                          child: Text(
                            target.code,
                            style: TextStyle(fontSize: 14, color: textColor),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.assignment_outlined,
                              size: 19, color: textColor),
                          tooltip: 'Paste converted value',
                          onPressed: () {
                            SoundHapticService.triggerKeyFeedback(
                                widget.controller.settings);
                            widget.onInsertRaw(
                                formatted.replaceAll(',', '').replaceAll('\u2009', ''));
                          },
                        ),
                        IconButton(
                          icon: Icon(Icons.functions, size: 19, color: textColor),
                          tooltip: 'Insert currency conversion',
                          onPressed: () {
                            SoundHapticService.triggerKeyFeedback(
                                widget.controller.settings);
                            widget.onInsertRaw(
                                '${_currInputCtrl.text.trim()} ${fromInfo.code} to ${target.code}');
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            height: 24,
            color: Color(theme.keypadMenuColor),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  updatedText,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _refreshingRates
                      ? null
                      : () async {
                          SoundHapticService.triggerKeyFeedback(
                              widget.controller.settings);
                          setState(() => _refreshingRates = true);
                          await widget.controller.refreshCurrencyRates();
                          if (mounted) {
                            setState(() => _refreshingRates = false);
                          }
                        },
                  child: _refreshingRates
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                              strokeWidth: 1.5, color: Colors.white),
                        )
                      : const Icon(Icons.refresh, size: 14, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCurrency(List<CurrencyInfo> list) async {
    String query = '';
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final filtered = list
              .where((c) =>
                  c.code.toLowerCase().contains(query.toLowerCase()) ||
                  c.description.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return AlertDialog(
            title: const Text('Select Currency'),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search currency code or name',
                      isDense: true,
                    ),
                    onChanged: (v) => setDlg(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final c = filtered[i];
                        return ListTile(
                          dense: true,
                          leading: Text(
                              kIsWeb ? c.code : c.flag,
                              style: TextStyle(
                                fontSize: kIsWeb ? 13 : 20,
                                fontWeight:
                                    kIsWeb ? FontWeight.w700 : FontWeight.normal,
                              )),
                          title: Text('${c.code} - ${c.description}'),
                          onTap: () => Navigator.of(ctx).pop(c.code),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null) {
      setState(() => _selectedCurrencyCode = picked);
    }
  }

  Widget _buildUserListsPad(CalcThemeColors theme) {
    final lists = widget.controller.userLists;
    final cardBg = Color(theme.editorBg);
    final textColor = Color(theme.editorText);

    if (lists.isEmpty) {
      return Container(
        color: cardBg,
        alignment: Alignment.center,
        child: TextButton.icon(
          onPressed: widget.onOpenCustomizeLists,
          icon: const Icon(Icons.add),
          label: const Text('Create User-defined List'),
        ),
      );
    }

    final idx = _selectedUserListIdx.clamp(0, lists.length - 1);
    final active = lists[idx];

    return Container(
      color: cardBg,
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemCount: lists.length + 1,
              itemBuilder: (_, i) {
                if (i == lists.length) {
                  return IconButton(
                    icon: Icon(Icons.edit, size: 18, color: textColor),
                    onPressed: widget.onOpenCustomizeLists,
                    tooltip: 'Manage User-defined Lists',
                  );
                }
                final sel = i == idx;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(lists[i].name),
                    selected: sel,
                    onSelected: (_) => setState(() => _selectedUserListIdx = i),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(6),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 2.5,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: active.items.length,
              itemBuilder: (_, i) {
                final item = active.items[i];
                return OutlinedButton(
                  onPressed: () {
                    SoundHapticService.triggerKeyFeedback(
                        widget.controller.settings);
                    widget.onInsertRaw(item.value);
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Color(theme.buttonBg),
                    side: BorderSide(color: Color(theme.buttonBorder)),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(theme.buttonText)),
                      ),
                      Text(
                        item.value.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10,
                            color: Color(theme.buttonText).withAlpha(170)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _KeypadCellButton extends StatefulWidget {
  final KeypadCell cell;
  final bool isPrimary;
  final double borderRadius;
  final AppSettings settings;
  final CalcThemeColors theme;
  final double fontSize;
  final ValueChanged<KeypadAction> onTrigger;

  const _KeypadCellButton({
    required this.cell,
    required this.isPrimary,
    required this.borderRadius,
    required this.settings,
    required this.theme,
    required this.fontSize,
    required this.onTrigger,
  });

  @override
  State<_KeypadCellButton> createState() => _KeypadCellButtonState();
}

class _KeypadCellButtonState extends State<_KeypadCellButton> {
  int _swipeDir = 0; // -1 up (sub1), 1 down (sub2)
  double _dragAccum = 0;
  bool _isPressed = false;
  Offset? _pointerDownPos;
  int? _activePointer;
  double _maxDx = 0;
  double _maxDy = 0;
  bool _handledGesture = false;

  void _fireAction(KeypadAction action) {
    if (_handledGesture) return;
    _handledGesture = true;
    widget.onTrigger(action);
  }

  bool get hasSubs => widget.cell.sub1 != null || widget.cell.sub2 != null;

  bool _isOperatorRole(KeypadAction action) {
    if (action.type == KeypadActionType.enter ||
        action.type == KeypadActionType.insertSubtotal) {
      return true;
    }
    const opLabels = {'+', '-', '×', '÷', '*', '/', '=', '%', '^', 'mod'};
    return action.category == 'Operator' || opLabels.contains(action.label);
  }

  bool _isUtilityRole(KeypadAction action) {
    if (action.type == KeypadActionType.backspace ||
        action.type == KeypadActionType.clearAll ||
        action.type == KeypadActionType.clearLine ||
        action.type == KeypadActionType.moveLeft ||
        action.type == KeypadActionType.moveRight ||
        action.type == KeypadActionType.moveLineStart ||
        action.type == KeypadActionType.moveLineEnd ||
        action.type == KeypadActionType.selectLineStart ||
        action.type == KeypadActionType.selectLineEnd ||
        action.type == KeypadActionType.insertLineRef ||
        action.type == KeypadActionType.insertFunction ||
        action.category == 'Command' ||
        action.category == 'Bitwise Operation') {
      return true;
    }
    return !widget.isPrimary && action.category != 'Number';
  }

  void _showSubPopup(BuildContext context) {
    if (!hasSubs) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final pos = box.localToGlobal(Offset.zero);
    final size = box.size;
    final sub1 = widget.cell.sub1;
    final sub2 = widget.cell.sub2;

    showDialog(
      context: context,
      barrierColor: Colors.black26,
      builder: (ctx) {
        return Stack(
          children: [
            Positioned(
              left: (pos.dx - 40).clamp(
                  8.0, MediaQuery.of(ctx).size.width - 210),
              top: (pos.dy - 72).clamp(
                  40.0, MediaQuery.of(ctx).size.height - 90),
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(4),
                color: Color(widget.theme.buttonBg),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (sub1 != null)
                        InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            widget.onTrigger(sub1);
                          },
                          child: Container(
                            width: 96,
                            height: size.height.clamp(52.0, 68.0),
                            alignment: Alignment.center,
                            child: Text(
                              sub1.label,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Color(widget.theme.buttonText),
                              ),
                            ),
                          ),
                        ),
                      if (sub1 != null && sub2 != null)
                        Container(
                            width: 1, height: 48, color: Colors.grey.shade300),
                      if (sub2 != null)
                        InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            widget.onTrigger(sub2);
                          },
                          child: Container(
                            width: 96,
                            height: size.height.clamp(52.0, 68.0),
                            alignment: Alignment.center,
                            child: Text(
                              sub2.label,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Color(widget.theme.buttonText),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final main = widget.cell.main;
    final sub1 = widget.cell.sub1;
    final sub2 = widget.cell.sub2;
    final isIosTheme = widget.theme.presetName.startsWith('iOS');

    final isOperator = main != null && _isOperatorRole(main);
    final isUtility = main != null && !isOperator && _isUtilityRole(main);

    late final Color baseBg;
    late final Color txtColor;

    if (main == null) {
      baseBg = Colors.transparent;
      txtColor = Color(widget.theme.buttonText);
    } else if (isOperator) {
      baseBg = isIosTheme
          ? const Color(0xFFFF9F0A)
          : Color(widget.theme.keypadMenuColor);
      txtColor = isIosTheme ||
              ThemeData.estimateBrightnessForColor(baseBg) == Brightness.dark
          ? Colors.white
          : const Color(0xFF1C1C1E);
    } else if (isUtility) {
      baseBg = Color(widget.theme.secondaryButtonBg);
      txtColor = Color(widget.theme.buttonText);
    } else {
      baseBg = Color(widget.theme.buttonBg);
      txtColor = Color(widget.theme.buttonText);
    }

    final bg = _swipeDir != 0
        ? Color.lerp(baseBg, Color(widget.theme.swipeEffectColor), 0.45)!
        : (_isPressed
            ? Color.lerp(baseBg, Colors.white, widget.theme.isDark ? 0.18 : 0.35)!
            : baseBg);

    final showOps =
        widget.settings.subButtonCaption == SubButtonCaption.operations;

    final enableSwipe = hasSubs &&
        widget.settings.subButtonInputMethod == SubButtonInputMethod.swipe;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: main == null
          ? null
          : (event) {
              _activePointer = event.pointer;
              _pointerDownPos = event.position;
              _maxDx = 0;
              _maxDy = 0;
              _handledGesture = false;
            },
      onPointerMove: main == null
          ? null
          : (event) {
              if (event.pointer != _activePointer || _pointerDownPos == null) {
                return;
              }
              _maxDx = math.max(
                  _maxDx, (event.position.dx - _pointerDownPos!.dx).abs());
              _maxDy = math.max(
                  _maxDy, (event.position.dy - _pointerDownPos!.dy).abs());
            },
      onPointerCancel: main == null
          ? null
          : (event) {
              if (event.pointer == _activePointer) {
                _activePointer = null;
                _pointerDownPos = null;
                _handledGesture = true;
                if (mounted && _isPressed) setState(() => _isPressed = false);
              }
            },
      onPointerUp: main == null
          ? null
          : (event) {
              if (event.pointer != _activePointer) return;
              final downPos = _pointerDownPos;
              final maxDx = _maxDx;
              final maxDy = _maxDy;
              _activePointer = null;
              _pointerDownPos = null;
              if (downPos == null) return;
              final box = context.findRenderObject() as RenderBox?;
              final insideButton = box != null &&
                  box.hasSize &&
                  box.paintBounds
                      .inflate(8.0)
                      .contains(box.globalToLocal(event.position));
              scheduleMicrotask(() {
                if (!mounted || _handledGesture) return;
                // Rescue minor thumb jitter inside the button that causes
                // TapGestureRecognizer to cancel under touch slop, while still
                // allowing horizontal PageView swipes or slide-off cancels.
                if (insideButton &&
                    maxDx < 18.0 &&
                    maxDy < 36.0 &&
                    _swipeDir == 0) {
                  _fireAction(main);
                }
                if (_isPressed) setState(() => _isPressed = false);
              });
            },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: main == null ? null : (_) => setState(() => _isPressed = true),
        onTapUp: main == null ? null : (_) => setState(() => _isPressed = false),
        onTapCancel:
            main == null ? null : () => setState(() => _isPressed = false),
        onTap: main == null ? null : () => _fireAction(main),
        onLongPress: (hasSubs &&
                widget.settings.subButtonInputMethod ==
                    SubButtonInputMethod.longTap)
            ? () {
                _handledGesture = true;
                setState(() => _isPressed = false);
                _showSubPopup(context);
              }
            : null,
        onVerticalDragStart: enableSwipe
            ? (_) {
                _dragAccum = 0;
                setState(() {
                  _isPressed = true;
                  _swipeDir = 0;
                });
              }
            : null,
        onVerticalDragUpdate: enableSwipe
            ? (details) {
                _dragAccum += details.delta.dy;
                final nextDir = _dragAccum < -18 && sub1 != null
                    ? -1
                    : (_dragAccum > 18 && sub2 != null ? 1 : 0);
                if (nextDir != _swipeDir) setState(() => _swipeDir = nextDir);
              }
            : null,
        onVerticalDragEnd: enableSwipe
            ? (_) {
                if (_swipeDir == -1 && sub1 != null) {
                  _fireAction(sub1);
                } else if (_swipeDir == 1 && sub2 != null) {
                  _fireAction(sub2);
                } else if (main != null) {
                  // Prevent slight touch/thumb jitter from swallowing a primary tap.
                  _fireAction(main);
                }
                _dragAccum = 0;
                setState(() {
                  _isPressed = false;
                  _swipeDir = 0;
                });
              }
            : null,
        onVerticalDragCancel: enableSwipe
            ? () {
                _dragAccum = 0;
                setState(() {
                  _isPressed = false;
                  _swipeDir = 0;
                });
              }
            : null,
        child: AnimatedScale(
        scale: _isPressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 80),
        child: main == null
            ? const SizedBox.shrink()
            : Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(widget.borderRadius),
                  border: (widget.theme.isDark || isOperator)
                      ? null
                      : Border.all(
                          color: Color(widget.theme.buttonBorder).withAlpha(180),
                          width: 0.6,
                        ),
                  boxShadow: [
                    BoxShadow(
                      color: (isOperator
                              ? baseBg
                              : Colors.black)
                          .withAlpha(isOperator
                              ? 75
                              : (widget.theme.isDark ? 60 : 18)),
                      blurRadius: isOperator ? 8 : 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Center(
                      child: _buildMainLabel(main, txtColor),
                    ),
                    if (hasSubs && showOps) ...[
                      if (sub1 != null)
                        Positioned(
                          top: 3,
                          left: 4,
                          right: 4,
                          child: Text(
                            sub1.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: txtColor.withAlpha(200),
                            ),
                          ),
                        ),
                      if (sub2 != null)
                        Positioned(
                          bottom: 3,
                          left: 4,
                          right: 4,
                          child: Text(
                            sub2.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: txtColor.withAlpha(200),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
        ),
      ),
    );
  }

  Widget _buildMainLabel(KeypadAction action, Color color) {
    if (action.type == KeypadActionType.backspace) {
      return Icon(Icons.backspace_outlined, size: widget.fontSize + 2, color: color);
    }
    if (action.type == KeypadActionType.enter) {
      return Icon(Icons.keyboard_return, size: widget.fontSize + 2, color: color);
    }
    if (action.type == KeypadActionType.moveLeft) {
      return Icon(Icons.arrow_back, size: widget.fontSize + 2, color: color);
    }
    if (action.type == KeypadActionType.moveRight) {
      return Icon(Icons.arrow_forward, size: widget.fontSize + 2, color: color);
    }
    final isWord = action.label.length > 2;
    return Text(
      action.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: isWord ? widget.fontSize - 3 : widget.fontSize,
        fontWeight: FontWeight.w500,
        color: color,
      ),
    );
  }
}
