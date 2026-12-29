import 'package:flutter/material.dart';
import '../../engine/calc_engine.dart';
import '../../models/app_settings.dart';
import '../../models/note_models.dart';
import '../../models/theme_presets.dart';

class SyntaxTextController extends TextEditingController {
  CalcEngine calcEngine;
  AppSettings settings;
  CalcThemeColors themeColors;
  Set<String> knownVars = const {};
  List<UserConstant> userConstants = const [];
  List<UserFunction> userFunctions = const [];

  SyntaxTextController({
    required this.calcEngine,
    required this.settings,
    required this.themeColors,
    super.text,
  });

  void updateConfig({
    required AppSettings settings,
    required CalcThemeColors themeColors,
    required Set<String> knownVars,
    required List<UserConstant> userConstants,
    required List<UserFunction> userFunctions,
  }) {
    this.settings = settings;
    this.themeColors = themeColors;
    this.knownVars = knownVars;
    this.userConstants = userConstants;
    this.userFunctions = userFunctions;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ??
        TextStyle(
          fontSize: settings.textSize,
          color: Color(themeColors.editorText),
        );
    final raw = text;
    if (raw.isEmpty) {
      return TextSpan(text: '', style: baseStyle);
    }

    final children = <InlineSpan>[];
    final lines = raw.split('\n');

    final wordColor = Color(themeColors.editorWordText);
    final opColor = Color.lerp(
        Color(themeColors.editorText), Color(themeColors.editorBg), 0.22)!;
    final varColor = themeColors.isDark
        ? const Color(0xFF64D2FF)
        : const Color(0xFF007AFF);
    final kwColor = Color(themeColors.keypadMenuColor);

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.isNotEmpty) {
        final spans = calcEngine.highlightLine(
          line,
          settings: settings,
          knownVars: knownVars,
          userConstants: userConstants,
          userFunctions: userFunctions,
        );
        int cursor = 0;
        for (final s in spans) {
          if (s.start > cursor) {
            children.add(TextSpan(
              text: line.substring(cursor, s.start),
              style: baseStyle,
            ));
          }
          final color = switch (s.kind) {
            SyntaxTokenKind.normal => Color(themeColors.editorText),
            SyntaxTokenKind.wordOrComment => wordColor,
            SyntaxTokenKind.operatorOrSymbol => opColor,
            SyntaxTokenKind.variableOrRef => varColor,
            SyntaxTokenKind.keyword => kwColor,
          };
          final isBaseBold = baseStyle.fontWeight == FontWeight.w700 ||
              baseStyle.fontWeight == FontWeight.w800 ||
              baseStyle.fontWeight == FontWeight.bold;
          children.add(TextSpan(
            text: line.substring(s.start, s.end),
            style: baseStyle.copyWith(
              color: color,
              fontWeight: s.kind == SyntaxTokenKind.keyword
                  ? (isBaseBold ? FontWeight.w800 : FontWeight.w600)
                  : baseStyle.fontWeight,
            ),
          ));
          cursor = s.end;
        }
        if (cursor < line.length) {
          children.add(TextSpan(
            text: line.substring(cursor),
            style: baseStyle,
          ));
        }
      }
      if (i < lines.length - 1) {
        children.add(TextSpan(text: '\n', style: baseStyle));
      }
    }

    return TextSpan(style: baseStyle, children: children);
  }
}
