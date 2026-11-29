import 'package:flutter/material.dart';

/// All customizable color properties matching CalcNote Pro Appearance Settings.
class CalcThemeColors {
  final String presetName;
  final int actionBarBg;
  final int actionBarText;
  final int sideMenuHeaderBg;
  final int sideMenuHeaderText;
  final int sideMenuBg;
  final int sideMenuText;
  final int editorBg;
  final int editorText;
  final int editorWordText;
  final int editorNegativeText;
  final int lineNoBg;
  final int lineNoText;
  final int ruledLineColor;
  final int caretRowBg;
  final int frameColor;
  final int keypadMenuColor;
  final int buttonBg;
  final int secondaryButtonBg;
  final int buttonBorder;
  final int buttonText;
  final int swipeEffectColor;

  const CalcThemeColors({
    required this.presetName,
    required this.actionBarBg,
    required this.actionBarText,
    required this.sideMenuHeaderBg,
    required this.sideMenuHeaderText,
    required this.sideMenuBg,
    required this.sideMenuText,
    required this.editorBg,
    required this.editorText,
    required this.editorWordText,
    required this.editorNegativeText,
    required this.lineNoBg,
    required this.lineNoText,
    required this.ruledLineColor,
    required this.caretRowBg,
    required this.frameColor,
    required this.keypadMenuColor,
    required this.buttonBg,
    required this.secondaryButtonBg,
    required this.buttonBorder,
    required this.buttonText,
    required this.swipeEffectColor,
  });

  CalcThemeColors copyWith({
    String? presetName,
    int? actionBarBg,
    int? actionBarText,
    int? sideMenuHeaderBg,
    int? sideMenuHeaderText,
    int? sideMenuBg,
    int? sideMenuText,
    int? editorBg,
    int? editorText,
    int? editorWordText,
    int? editorNegativeText,
    int? lineNoBg,
    int? lineNoText,
    int? ruledLineColor,
    int? caretRowBg,
    int? frameColor,
    int? keypadMenuColor,
    int? buttonBg,
    int? secondaryButtonBg,
    int? buttonBorder,
    int? buttonText,
    int? swipeEffectColor,
  }) {
    return CalcThemeColors(
      presetName: presetName ?? this.presetName,
      actionBarBg: actionBarBg ?? this.actionBarBg,
      actionBarText: actionBarText ?? this.actionBarText,
      sideMenuHeaderBg: sideMenuHeaderBg ?? this.sideMenuHeaderBg,
      sideMenuHeaderText: sideMenuHeaderText ?? this.sideMenuHeaderText,
      sideMenuBg: sideMenuBg ?? this.sideMenuBg,
      sideMenuText: sideMenuText ?? this.sideMenuText,
      editorBg: editorBg ?? this.editorBg,
      editorText: editorText ?? this.editorText,
      editorWordText: editorWordText ?? this.editorWordText,
      editorNegativeText: editorNegativeText ?? this.editorNegativeText,
      lineNoBg: lineNoBg ?? this.lineNoBg,
      lineNoText: lineNoText ?? this.lineNoText,
      ruledLineColor: ruledLineColor ?? this.ruledLineColor,
      caretRowBg: caretRowBg ?? this.caretRowBg,
      frameColor: frameColor ?? this.frameColor,
      keypadMenuColor: keypadMenuColor ?? this.keypadMenuColor,
      buttonBg: buttonBg ?? this.buttonBg,
      secondaryButtonBg: secondaryButtonBg ?? this.secondaryButtonBg,
      buttonBorder: buttonBorder ?? this.buttonBorder,
      buttonText: buttonText ?? this.buttonText,
      swipeEffectColor: swipeEffectColor ?? this.swipeEffectColor,
    );
  }

  Map<String, dynamic> toJson() => {
        'presetName': presetName,
        'actionBarBg': actionBarBg,
        'actionBarText': actionBarText,
        'sideMenuHeaderBg': sideMenuHeaderBg,
        'sideMenuHeaderText': sideMenuHeaderText,
        'sideMenuBg': sideMenuBg,
        'sideMenuText': sideMenuText,
        'editorBg': editorBg,
        'editorText': editorText,
        'editorWordText': editorWordText,
        'editorNegativeText': editorNegativeText,
        'lineNoBg': lineNoBg,
        'lineNoText': lineNoText,
        'ruledLineColor': ruledLineColor,
        'caretRowBg': caretRowBg,
        'frameColor': frameColor,
        'keypadMenuColor': keypadMenuColor,
        'buttonBg': buttonBg,
        'secondaryButtonBg': secondaryButtonBg,
        'buttonBorder': buttonBorder,
        'buttonText': buttonText,
        'swipeEffectColor': swipeEffectColor,
      };

  factory CalcThemeColors.fromJson(Map<String, dynamic> json,
      {CalcThemeColors? fallback}) {
    final base = fallback ?? CalcThemePresets.iosTitanium;
    return CalcThemeColors(
      presetName: json['presetName'] as String? ?? base.presetName,
      actionBarBg: json['actionBarBg'] as int? ?? base.actionBarBg,
      actionBarText: json['actionBarText'] as int? ?? base.actionBarText,
      sideMenuHeaderBg:
          json['sideMenuHeaderBg'] as int? ?? base.sideMenuHeaderBg,
      sideMenuHeaderText:
          json['sideMenuHeaderText'] as int? ?? base.sideMenuHeaderText,
      sideMenuBg: json['sideMenuBg'] as int? ?? base.sideMenuBg,
      sideMenuText: json['sideMenuText'] as int? ?? base.sideMenuText,
      editorBg: json['editorBg'] as int? ?? base.editorBg,
      editorText: json['editorText'] as int? ?? base.editorText,
      editorWordText: json['editorWordText'] as int? ?? base.editorWordText,
      editorNegativeText:
          json['editorNegativeText'] as int? ?? base.editorNegativeText,
      lineNoBg: json['lineNoBg'] as int? ?? base.lineNoBg,
      lineNoText: json['lineNoText'] as int? ?? base.lineNoText,
      ruledLineColor: json['ruledLineColor'] as int? ?? base.ruledLineColor,
      caretRowBg: json['caretRowBg'] as int? ?? base.caretRowBg,
      frameColor: json['frameColor'] as int? ?? base.frameColor,
      keypadMenuColor: json['keypadMenuColor'] as int? ?? base.keypadMenuColor,
      buttonBg: json['buttonBg'] as int? ?? base.buttonBg,
      secondaryButtonBg:
          json['secondaryButtonBg'] as int? ?? base.secondaryButtonBg,
      buttonBorder: json['buttonBorder'] as int? ?? base.buttonBorder,
      buttonText: json['buttonText'] as int? ?? base.buttonText,
      swipeEffectColor:
          json['swipeEffectColor'] as int? ?? base.swipeEffectColor,
    );
  }

  bool get isDark => ThemeData.estimateBrightnessForColor(Color(editorBg)) ==
      Brightness.dark;

  /// High-contrast accent safe to draw over an arbitrary [surface] color.
  Color contrastAccentOn(Color surface) {
    final bgDark =
        ThemeData.estimateBrightnessForColor(surface) == Brightness.dark;
    final accent = Color(keypadMenuColor);
    final hsl = HSLColor.fromColor(accent);
    if (!bgDark) {
      return hsl.lightness > 0.42 ? hsl.withLightness(0.34).toColor() : accent;
    }
    return hsl.lightness < 0.55 ? hsl.withLightness(0.66).toColor() : accent;
  }

  /// High-contrast accent safe on light/dark Scaffold and Card surfaces.
  Color get readableAccent => contrastAccentOn(
      isDark ? const Color(0xFF1C1C1E) : Colors.white);

  /// Legible icon/text foreground color on top of [readableAccent].
  Color get readableAccentForeground =>
      readableAccent.computeLuminance() > 0.42
          ? const Color(0xFF1C1C1E)
          : Colors.white;
}

/// Smart Calc iPhone-inspired Titanium & Obsidian themes + customizable presets.
class CalcThemePresets {
  static const CalcThemeColors iosTitanium = CalcThemeColors(
    presetName: 'iOS Titanium',
    actionBarBg: 0xFFF2F2F7,
    actionBarText: 0xFF1C1C1E,
    sideMenuHeaderBg: 0xFF1C1C1E,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFF9F9FB,
    sideMenuText: 0xFF1C1C1E,
    editorBg: 0xFFFFFFFF,
    editorText: 0xFF1C1C1E,
    editorWordText: 0xFF248A3D,
    editorNegativeText: 0xFFFF3B30,
    lineNoBg: 0xFFF9F9FB,
    lineNoText: 0xFF8E8E93,
    ruledLineColor: 0xFFECECF0,
    caretRowBg: 0xFFFFF6EB,
    frameColor: 0xFFF2F2F7,
    keypadMenuColor: 0xFFFF9500,
    buttonBg: 0xFFFFFFFF,
    secondaryButtonBg: 0xFFD8D8DF,
    buttonBorder: 0xFFE2E2EA,
    buttonText: 0xFF1C1C1E,
    swipeEffectColor: 0xFFFF9F0A,
  );

  static const CalcThemeColors smartIndigo = CalcThemeColors(
    presetName: 'Smart Indigo',
    actionBarBg: 0xFF283593,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF1A237E,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFAFBFD,
    sideMenuText: 0xFF1E293B,
    editorBg: 0xFFF6F8FC,
    editorText: 0xFF1E293B,
    editorWordText: 0xFF00897B,
    editorNegativeText: 0xFFE11D48,
    lineNoBg: 0xFFE8EDF6,
    lineNoText: 0xFF3949AB,
    ruledLineColor: 0xFFE2E8F0,
    caretRowBg: 0xFFEBF0FA,
    frameColor: 0xFFE2E8F3,
    keypadMenuColor: 0xFF283593,
    buttonBg: 0xFFFFFFFF,
    secondaryButtonBg: 0xFFDFE6F6,
    buttonBorder: 0xFFD0D9EE,
    buttonText: 0xFF1E293B,
    swipeEffectColor: 0xFF00B8D4,
  );

  static const CalcThemeColors classicSky = CalcThemeColors(
    presetName: 'Sky Blue',
    actionBarBg: 0xFF0288D1,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF01579B,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFFFFFFF,
    editorText: 0xFF212121,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFF2F2F2,
    lineNoText: 0xFFB71C1C,
    ruledLineColor: 0xFFE6E6E6,
    caretRowBg: 0xFFF5F9FC,
    frameColor: 0xFFE0E0E0,
    keypadMenuColor: 0xFF0288D1,
    buttonBg: 0xFFFFFFFF,
    secondaryButtonBg: 0xFFCFD8DC,
    buttonBorder: 0xFFE0E0E0,
    buttonText: 0xFF111111,
    swipeEffectColor: 0xFF29B6F6,
  );

  static const CalcThemeColors defaultBlue = iosTitanium;

  static const CalcThemeColors pink = CalcThemeColors(
    presetName: 'Pink',
    actionBarBg: 0xFFD81B60,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF880E4F,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFFCE4EC,
    editorText: 0xFF212121,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFC62828,
    lineNoBg: 0xFFF8BBD0,
    lineNoText: 0xFF880E4F,
    ruledLineColor: 0xFFF48FB1,
    caretRowBg: 0xFFFADAE5,
    frameColor: 0xFFF8BBD0,
    keypadMenuColor: 0xFFD81B60,
    buttonBg: 0xFFFFF5F8,
    secondaryButtonBg: 0xFFF8BBD0,
    buttonBorder: 0xFFF48FB1,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFF06292,
  );

  static const CalcThemeColors purple = CalcThemeColors(
    presetName: 'Purple',
    actionBarBg: 0xFF7B1FA2,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF4A148C,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFF3E5F5,
    editorText: 0xFF212121,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFE1BEE7,
    lineNoText: 0xFF4A148C,
    ruledLineColor: 0xFFCE93D8,
    caretRowBg: 0xFFEBD3F0,
    frameColor: 0xFFE1BEE7,
    keypadMenuColor: 0xFF7B1FA2,
    buttonBg: 0xFFFAF4FC,
    secondaryButtonBg: 0xFFE1BEE7,
    buttonBorder: 0xFFCE93D8,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFBA68C8,
  );

  static const CalcThemeColors blue = CalcThemeColors(
    presetName: 'Blue',
    actionBarBg: 0xFF1976D2,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF0D47A1,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFE3F2FD,
    editorText: 0xFF1A237E,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFBBDEFB,
    lineNoText: 0xFF0D47A1,
    ruledLineColor: 0xFF90CAF9,
    caretRowBg: 0xFFD6EBFC,
    frameColor: 0xFFBBDEFB,
    keypadMenuColor: 0xFF1976D2,
    buttonBg: 0xFFF5FAFF,
    secondaryButtonBg: 0xFFBBDEFB,
    buttonBorder: 0xFF90CAF9,
    buttonText: 0xFF111111,
    swipeEffectColor: 0xFF64B5F6,
  );

  static const CalcThemeColors teal = CalcThemeColors(
    presetName: 'Teal',
    actionBarBg: 0xFF00796B,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF004D40,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFE0F2F1,
    editorText: 0xFF212121,
    editorWordText: 0xFF1B5E20,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFB2DFDB,
    lineNoText: 0xFF004D40,
    ruledLineColor: 0xFF80CBC4,
    caretRowBg: 0xFFD0EBE9,
    frameColor: 0xFFB2DFDB,
    keypadMenuColor: 0xFF00796B,
    buttonBg: 0xFFF2FAF9,
    secondaryButtonBg: 0xFFB2DFDB,
    buttonBorder: 0xFF80CBC4,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFF4DB6AC,
  );

  static const CalcThemeColors green = CalcThemeColors(
    presetName: 'Green',
    actionBarBg: 0xFF388E3C,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF1B5E20,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFE8F5E9,
    editorText: 0xFF212121,
    editorWordText: 0xFF1B5E20,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFC8E6C9,
    lineNoText: 0xFF1B5E20,
    ruledLineColor: 0xFFA5D6A7,
    caretRowBg: 0xFFDCEDD9,
    frameColor: 0xFFC8E6C9,
    keypadMenuColor: 0xFF388E3C,
    buttonBg: 0xFFF5FBF5,
    secondaryButtonBg: 0xFFC8E6C9,
    buttonBorder: 0xFFA5D6A7,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFF81C784,
  );

  static const CalcThemeColors lightGreen = CalcThemeColors(
    presetName: 'Light Green',
    actionBarBg: 0xFF689F38,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF33691E,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFF1F8E9,
    editorText: 0xFF212121,
    editorWordText: 0xFF33691E,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFDCEDC8,
    lineNoText: 0xFF33691E,
    ruledLineColor: 0xFFC5E1A5,
    caretRowBg: 0xFFE6F2D9,
    frameColor: 0xFFDCEDC8,
    keypadMenuColor: 0xFF689F38,
    buttonBg: 0xFFF9FCF5,
    secondaryButtonBg: 0xFFDCEDC8,
    buttonBorder: 0xFFC5E1A5,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFAED581,
  );

  static const CalcThemeColors lime = CalcThemeColors(
    presetName: 'Lime',
    actionBarBg: 0xFFAFB42B,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF827717,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFF9FBE7,
    editorText: 0xFF212121,
    editorWordText: 0xFF33691E,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFF0F4C3,
    lineNoText: 0xFF827717,
    ruledLineColor: 0xFFE6EE9C,
    caretRowBg: 0xFFF3F6D3,
    frameColor: 0xFFF0F4C3,
    keypadMenuColor: 0xFF9E9D24,
    buttonBg: 0xFFFCFDF3,
    secondaryButtonBg: 0xFFF0F4C3,
    buttonBorder: 0xFFE6EE9C,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFDCE775,
  );

  static const CalcThemeColors orange = CalcThemeColors(
    presetName: 'Orange',
    actionBarBg: 0xFFF57C00,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFFE65100,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFFFF3E0,
    editorText: 0xFF212121,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFFFE0B2,
    lineNoText: 0xFFE65100,
    ruledLineColor: 0xFFFFCC80,
    caretRowBg: 0xFFFFEAD0,
    frameColor: 0xFFFFE0B2,
    keypadMenuColor: 0xFFF57C00,
    buttonBg: 0xFFFFFAF2,
    secondaryButtonBg: 0xFFFFE0B2,
    buttonBorder: 0xFFFFCC80,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFFFB74D,
  );

  static const CalcThemeColors brown = CalcThemeColors(
    presetName: 'Brown',
    actionBarBg: 0xFF5D4037,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF3E2723,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFFFFFFFF,
    sideMenuText: 0xFF212121,
    editorBg: 0xFFEFEBE9,
    editorText: 0xFF212121,
    editorWordText: 0xFF2E7D32,
    editorNegativeText: 0xFFD81B60,
    lineNoBg: 0xFFD7CCC8,
    lineNoText: 0xFF3E2723,
    ruledLineColor: 0xFFBCAAA4,
    caretRowBg: 0xFFE5DEDB,
    frameColor: 0xFFD7CCC8,
    keypadMenuColor: 0xFF5D4037,
    buttonBg: 0xFFFAF8F7,
    secondaryButtonBg: 0xFFD7CCC8,
    buttonBorder: 0xFFBCAAA4,
    buttonText: 0xFF212121,
    swipeEffectColor: 0xFFA1887F,
  );

  /// Premium iPhone Obsidian Dark theme (Black/Charcoal + Vivid Orange).
  static const CalcThemeColors iosObsidian = CalcThemeColors(
    presetName: 'iOS Obsidian',
    actionBarBg: 0xFF0E0E12,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF1C1C1E,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFF141418,
    sideMenuText: 0xFFF5F5F7,
    editorBg: 0xFF1C1C1E,
    editorText: 0xFFFFFFFF,
    editorWordText: 0xFF30D158,
    editorNegativeText: 0xFFFF453A,
    lineNoBg: 0xFF18181B,
    lineNoText: 0xFF8E8E93,
    ruledLineColor: 0xFF2C2C2E,
    caretRowBg: 0xFF2B231A,
    frameColor: 0xFF000000,
    keypadMenuColor: 0xFFFF9F0A,
    buttonBg: 0xFF333336,
    secondaryButtonBg: 0xFF636366,
    buttonBorder: 0xFF2C2C2E,
    buttonText: 0xFFFFFFFF,
    swipeEffectColor: 0xFFFF9F0A,
  );

  /// Smart Calc default Midnight Dark theme.
  static const CalcThemeColors smartMidnight = CalcThemeColors(
    presetName: 'Smart Midnight',
    actionBarBg: 0xFF312E81,
    actionBarText: 0xFFFFFFFF,
    sideMenuHeaderBg: 0xFF1E1B4B,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFF111827,
    sideMenuText: 0xFFE2E8F0,
    editorBg: 0xFF0F172A,
    editorText: 0xFF38BDF8,
    editorWordText: 0xFF34D399,
    editorNegativeText: 0xFFFB7185,
    lineNoBg: 0xFF131C31,
    lineNoText: 0xFF818CF8,
    ruledLineColor: 0xFF1E293B,
    caretRowBg: 0xFF1E293B,
    frameColor: 0xFF1E293B,
    keypadMenuColor: 0xFF38BDF8,
    buttonBg: 0xFF141E33,
    secondaryButtonBg: 0xFF233252,
    buttonBorder: 0xFF28354E,
    buttonText: 0xFFE2E8F0,
    swipeEffectColor: 0xFF00B8D4,
  );

  /// Classic Monokai Dark theme preset.
  static const CalcThemeColors darkMonokai = CalcThemeColors(
    presetName: 'Monokai Dark',
    actionBarBg: 0xFF00796B,
    actionBarText: 0xFFE0E0E0,
    sideMenuHeaderBg: 0xFF004D40,
    sideMenuHeaderText: 0xFFFFFFFF,
    sideMenuBg: 0xFF212121,
    sideMenuText: 0xFFE0E0E0,
    editorBg: 0xFF272822,
    editorText: 0xFFA6E22E,
    editorWordText: 0xFF81C784,
    editorNegativeText: 0xFFF92672,
    lineNoBg: 0xFF272822,
    lineNoText: 0xFF75715E,
    ruledLineColor: 0xFF3A3B32,
    caretRowBg: 0xFF32332B,
    frameColor: 0xFF424242,
    keypadMenuColor: 0xFF66D9EF,
    buttonBg: 0xFF272822,
    secondaryButtonBg: 0xFF263238,
    buttonBorder: 0xFF424242,
    buttonText: 0xFF66D9EF,
    swipeEffectColor: 0xFF00ACC1,
  );

  static const List<CalcThemeColors> allLightPresets = [
    iosTitanium,
    smartIndigo,
    classicSky,
    pink,
    purple,
    blue,
    teal,
    green,
    lightGreen,
    lime,
    orange,
    brown,
  ];

  static const List<CalcThemeColors> allPresets = [
    iosTitanium,
    iosObsidian,
    smartIndigo,
    classicSky,
    pink,
    purple,
    blue,
    teal,
    green,
    lightGreen,
    lime,
    orange,
    brown,
    smartMidnight,
    darkMonokai,
  ];
}
