import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import 'syntax_text_controller.dart';

/// In-app translucent draggable & resizable Floating Widget (mirrors CalcNote Pro's floating_widget.png).
class FloatingOverlayCard extends StatefulWidget {
  final AppController controller;
  final VoidCallback onOpenFiles;
  final VoidCallback onClose;

  const FloatingOverlayCard({
    super.key,
    required this.controller,
    required this.onOpenFiles,
    required this.onClose,
  });

  @override
  State<FloatingOverlayCard> createState() => _FloatingOverlayCardState();
}

class _FloatingOverlayCardState extends State<FloatingOverlayCard> {
  Offset _offset = const Offset(28, 96);
  Size _size = const Size(275, 295);
  late final SyntaxTextController _textCtrl;

  @override
  void initState() {
    super.initState();
    _textCtrl = SyntaxTextController(
      calcEngine: widget.controller.calcEngine,
      settings: widget.controller.settings,
      themeColors: widget.controller.settings
          .activeTheme(ThemeMode.light == ThemeMode.dark),
      text: widget.controller.currentText,
    );
    widget.controller.addListener(_syncFromController);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _textCtrl.dispose();
    super.dispose();
  }

  void _syncFromController() {
    if (!mounted) return;
    if (_textCtrl.text != widget.controller.currentText) {
      _textCtrl.text = widget.controller.currentText;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final theme = settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final opacity = settings.floatingWidgetOpacity.clamp(0.3, 1.0);
    final eval = widget.controller.evalResult;
    final lines = _textCtrl.text.split('\n');

    return Positioned(
      left: _offset.dx,
      top: _offset.dy,
      child: Material(
        color: Colors.transparent,
        elevation: 10,
        child: Opacity(
          opacity: opacity,
          child: Container(
            width: _size.width,
            height: _size.height,
            decoration: BoxDecoration(
              color: Color(theme.editorBg).withAlpha(240),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: theme.readableAccent, width: 1.5),
            ),
            child: Column(
              children: [
                // Drag Handle Header matching floating_widget.png
                GestureDetector(
                  onPanUpdate: (d) {
                    setState(() {
                      _offset += d.delta;
                    });
                  },
                  child: Container(
                    height: 36,
                    color: Color(theme.actionBarBg),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: widget.onClose,
                          child: Icon(Icons.close,
                              color: Color(theme.actionBarText), size: 20),
                        ),
                        Expanded(
                          child: Icon(Icons.open_with,
                              color: Color(theme.actionBarText), size: 18),
                        ),
                        const SizedBox(width: 20),
                      ],
                    ),
                  ),
                ),
                // Mini Toolbar matching floating_widget.png (+, folder, calculator, trash)
                Container(
                  height: 34,
                  color: Color(theme.frameColor),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.add,
                            size: 18,
                            color: theme
                                .contrastAccentOn(Color(theme.frameColor))),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32),
                        tooltip: 'New File',
                        onPressed: () => widget.controller.newFile(),
                      ),
                      IconButton(
                        icon: Icon(Icons.folder,
                            size: 18,
                            color: theme
                                .contrastAccentOn(Color(theme.frameColor))),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32),
                        tooltip: 'Open File / Draft',
                        onPressed: widget.onOpenFiles,
                      ),
                      IconButton(
                        icon: Icon(Icons.calculate,
                            size: 18,
                            color: theme
                                .contrastAccentOn(Color(theme.frameColor))),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32),
                        tooltip: 'Return to Full Smart Calc',
                        onPressed: widget.onClose,
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(Icons.delete_forever,
                            size: 18,
                            color: theme
                                .contrastAccentOn(Color(theme.frameColor))),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32),
                        tooltip: 'Clear all',
                        onPressed: () => widget.controller.updateText(''),
                      ),
                    ],
                  ),
                ),
                // Body with line numbers, editor, and results
                Expanded(
                  child: Stack(
                    children: [
                      SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 24,
                              child: Column(
                                children: List.generate(
                                  lines.length.clamp(4, 100),
                                  (i) => Container(
                                    height: 22,
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 4),
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(theme.lineNoText),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Container(
                                width: 1,
                                height: (lines.length.clamp(4, 100)) * 22.0,
                                color: Color(theme.frameColor)),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _textCtrl,
                                maxLines: null,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 22.0 / 14.0,
                                  color: Color(theme.editorText),
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding:
                                      EdgeInsets.symmetric(horizontal: 6),
                                ),
                                onChanged: (val) =>
                                    widget.controller.updateText(val),
                              ),
                            ),
                            Container(
                                width: 1,
                                height: (lines.length.clamp(4, 100)) * 22.0,
                                color: Color(theme.frameColor)),
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: List.generate(eval.lines.length, (i) {
                                  final r = eval.lines[i];
                                  return Container(
                                    height: 22,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      r.formattedResult,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: (r.value ?? 0) < 0
                                            ? Color(theme.editorNegativeText)
                                            : Color(theme.editorText),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Bottom-right resize handle matching floating_widget.png
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: GestureDetector(
                          onPanUpdate: (d) {
                            setState(() {
                              _size = Size(
                                (_size.width + d.delta.dx).clamp(210, 420),
                                (_size.height + d.delta.dy).clamp(180, 480),
                              );
                            });
                          },
                          child: Icon(
                            Icons.signal_cellular_4_bar,
                            size: 16,
                            color: theme.contrastAccentOn(Color(theme.editorBg)),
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
      ),
    );
  }
}
