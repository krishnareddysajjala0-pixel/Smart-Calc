import 'theme_presets.dart';

enum AngleUnit { degrees, radians, gradians }

enum RoundingBehavior { halfUp, roundUp, roundDown, halfEven }

enum ResultDisplayFormat {
  commaDot, // 1,234,567.89
  thinSpaceDot, // 1 234 567.89 (v2.25.x)
  plainDot, // 1234567.89
  dotComma, // 1.234.567,89
  spaceComma, // 1 234 567,89
  indianCommaDot, // 12,34,567.89
}

enum ResultAlignment { left, right }

enum KeyArrangement { calculator, phone }

enum SubButtonCaption { operations, ellipsis }

enum SubButtonInputMethod { longTap, swipe }

enum KeypadButtonSize { small, medium, large }

enum AppThemeMode { light, dark, system }

enum WhatsAppSharePreference { image, pdf, ask }

enum TabletLayoutMode { auto, phone, tablet }

class ResultDialogConfig {
  final bool showDecimal;
  final bool showHex;
  final bool showBinary;
  final bool showOctal;
  final bool showTaxIncluded;
  final bool showTaxExcluded;

  const ResultDialogConfig({
    this.showDecimal = true,
    this.showHex = true,
    this.showBinary = true,
    this.showOctal = false,
    this.showTaxIncluded = true,
    this.showTaxExcluded = true,
  });

  ResultDialogConfig copyWith({
    bool? showDecimal,
    bool? showHex,
    bool? showBinary,
    bool? showOctal,
    bool? showTaxIncluded,
    bool? showTaxExcluded,
  }) =>
      ResultDialogConfig(
        showDecimal: showDecimal ?? this.showDecimal,
        showHex: showHex ?? this.showHex,
        showBinary: showBinary ?? this.showBinary,
        showOctal: showOctal ?? this.showOctal,
        showTaxIncluded: showTaxIncluded ?? this.showTaxIncluded,
        showTaxExcluded: showTaxExcluded ?? this.showTaxExcluded,
      );

  Map<String, dynamic> toJson() => {
        'showDecimal': showDecimal,
        'showHex': showHex,
        'showBinary': showBinary,
        'showOctal': showOctal,
        'showTaxIncluded': showTaxIncluded,
        'showTaxExcluded': showTaxExcluded,
      };

  factory ResultDialogConfig.fromJson(Map<String, dynamic> json) =>
      ResultDialogConfig(
        showDecimal: json['showDecimal'] as bool? ?? true,
        showHex: json['showHex'] as bool? ?? true,
        showBinary: json['showBinary'] as bool? ?? true,
        showOctal: json['showOctal'] as bool? ?? false,
        showTaxIncluded: json['showTaxIncluded'] as bool? ?? true,
        showTaxExcluded: json['showTaxExcluded'] as bool? ?? true,
      );
}

class AppSettings {
  // Basic / UI Settings
  final bool noScreenTimeout;
  final bool showActionBar;
  final bool fullScreenMode;
  final TabletLayoutMode tabletLayoutMode;

  // Calculation Settings
  final bool highPrecision;
  final AngleUnit angleUnit;
  final int decimalPlaces;
  final RoundingBehavior roundingBehavior;
  final ResultDisplayFormat resultDisplayFormat;
  final String displayCurrencyCode;
  final String dateFormat;
  final ResultAlignment resultAlignment;
  final bool fixDecimalPlaces;
  final String lineRefSymbol; // '$' or '#'
  final String subtotalKeyword;
  final bool useCurrencyConverter;
  final ResultDialogConfig resultDialogConfig;

  // Result / Tax Settings
  final double taxRate;
  final int taxDecimalPlaces;
  final RoundingBehavior taxRoundingBehavior;

  // Editor Settings
  final String fontFamily;
  final double textSize;
  final double lineNoTextSize;
  final double resultTextSize;
  final double totalTextSize;
  final bool showLineNumbers;
  final bool showRuledLine;
  final bool caretRowHighlighting;
  final bool insertSmartSpaces;
  final bool boldEditorText;
  final String voiceLocaleId;
  final bool exportIncludeDate;
  final String exportBusinessHeader;
  final WhatsAppSharePreference whatsAppSharePreference;

  // Keypad Settings
  final KeyArrangement keyArrangement;
  final KeypadButtonSize buttonTextSize;
  final bool vibrateOnTouch;
  final bool playSoundOnTouch;
  final SubButtonCaption subButtonCaption;
  final SubButtonInputMethod subButtonInputMethod;
  final bool usePopupKeypad;
  final bool fitHeightToSoftKeyboard;
  final double keypadHeightPercent;
  final KeypadButtonSize keypadMenuSize;

  // File Settings
  final bool ellipsizeLongFilename;
  final int maxDrafts;

  // Floating Widget
  final bool floatingWidgetEnabled;
  final double floatingWidgetOpacity;

  // Security (v2.25.110)
  final bool passcodeEnabled;
  final String passcode;
  final bool biometricEnabled;

  // Google Drive Cloud Backup
  final bool googleDriveAutoBackup;
  final bool googleDriveIncludeSettings;
  final String googleDriveCustomClientId;

  // Appearance (separate Light and Dark themes per v2.25.110)
  final AppThemeMode appThemeMode;
  final CalcThemeColors lightTheme;
  final CalcThemeColors darkTheme;

  const AppSettings({
    this.noScreenTimeout = false,
    this.showActionBar = true,
    this.fullScreenMode = false,
    this.tabletLayoutMode = TabletLayoutMode.auto,
    this.highPrecision = false,
    this.angleUnit = AngleUnit.radians,
    this.decimalPlaces = 2,
    this.roundingBehavior = RoundingBehavior.halfUp,
    this.resultDisplayFormat = ResultDisplayFormat.indianCommaDot,
    this.displayCurrencyCode = 'INR',
    this.dateFormat = 'yyyy/MM/dd',
    this.resultAlignment = ResultAlignment.right,
    this.fixDecimalPlaces = false,
    this.lineRefSymbol = '\$',
    this.subtotalKeyword = 'Subtotal',
    this.useCurrencyConverter = true,
    this.resultDialogConfig = const ResultDialogConfig(),
    this.taxRate = 8.0,
    this.taxDecimalPlaces = 0,
    this.taxRoundingBehavior = RoundingBehavior.halfUp,
    this.fontFamily = 'Sans',
    this.textSize = 16.0,
    this.lineNoTextSize = 15.0,
    this.resultTextSize = 16.0,
    this.totalTextSize = 16.0,
    this.showLineNumbers = true,
    this.showRuledLine = false,
    this.caretRowHighlighting = true,
    this.insertSmartSpaces = true,
    this.boldEditorText = false,
    this.voiceLocaleId = '',
    this.exportIncludeDate = true,
    this.exportBusinessHeader = '',
    this.whatsAppSharePreference = WhatsAppSharePreference.image,
    this.keyArrangement = KeyArrangement.calculator,
    this.buttonTextSize = KeypadButtonSize.medium,
    this.vibrateOnTouch = true,
    this.playSoundOnTouch = true,
    this.subButtonCaption = SubButtonCaption.ellipsis,
    this.subButtonInputMethod = SubButtonInputMethod.longTap,
    this.usePopupKeypad = true,
    this.fitHeightToSoftKeyboard = true,
    this.keypadHeightPercent = 43.0,
    this.keypadMenuSize = KeypadButtonSize.medium,
    this.ellipsizeLongFilename = true,
    this.maxDrafts = 50,
    this.floatingWidgetEnabled = false,
    this.floatingWidgetOpacity = 0.85,
    this.passcodeEnabled = false,
    this.passcode = '',
    this.biometricEnabled = false,
    this.googleDriveAutoBackup = false,
    this.googleDriveIncludeSettings = true,
    this.googleDriveCustomClientId = '',
    this.appThemeMode = AppThemeMode.light,
    this.lightTheme = CalcThemePresets.iosTitanium,
    this.darkTheme = CalcThemePresets.iosObsidian,
  });

  CalcThemeColors activeTheme(bool systemIsDark) {
    switch (appThemeMode) {
      case AppThemeMode.light:
        return lightTheme;
      case AppThemeMode.dark:
        return darkTheme;
      case AppThemeMode.system:
        return systemIsDark ? darkTheme : lightTheme;
    }
  }

  AppSettings copyWith({
    bool? noScreenTimeout,
    bool? showActionBar,
    bool? fullScreenMode,
    TabletLayoutMode? tabletLayoutMode,
    bool? highPrecision,
    AngleUnit? angleUnit,
    int? decimalPlaces,
    RoundingBehavior? roundingBehavior,
    ResultDisplayFormat? resultDisplayFormat,
    String? displayCurrencyCode,
    String? dateFormat,
    ResultAlignment? resultAlignment,
    bool? fixDecimalPlaces,
    String? lineRefSymbol,
    String? subtotalKeyword,
    bool? useCurrencyConverter,
    ResultDialogConfig? resultDialogConfig,
    double? taxRate,
    int? taxDecimalPlaces,
    RoundingBehavior? taxRoundingBehavior,
    String? fontFamily,
    double? textSize,
    double? lineNoTextSize,
    double? resultTextSize,
    double? totalTextSize,
    bool? showLineNumbers,
    bool? showRuledLine,
    bool? caretRowHighlighting,
    bool? insertSmartSpaces,
    bool? boldEditorText,
    String? voiceLocaleId,
    bool? exportIncludeDate,
    String? exportBusinessHeader,
    WhatsAppSharePreference? whatsAppSharePreference,
    KeyArrangement? keyArrangement,
    KeypadButtonSize? buttonTextSize,
    bool? vibrateOnTouch,
    bool? playSoundOnTouch,
    SubButtonCaption? subButtonCaption,
    SubButtonInputMethod? subButtonInputMethod,
    bool? usePopupKeypad,
    bool? fitHeightToSoftKeyboard,
    double? keypadHeightPercent,
    KeypadButtonSize? keypadMenuSize,
    bool? ellipsizeLongFilename,
    int? maxDrafts,
    bool? floatingWidgetEnabled,
    double? floatingWidgetOpacity,
    bool? passcodeEnabled,
    String? passcode,
    bool? biometricEnabled,
    bool? googleDriveAutoBackup,
    bool? googleDriveIncludeSettings,
    String? googleDriveCustomClientId,
    AppThemeMode? appThemeMode,
    CalcThemeColors? lightTheme,
    CalcThemeColors? darkTheme,
  }) {
    return AppSettings(
      noScreenTimeout: noScreenTimeout ?? this.noScreenTimeout,
      showActionBar: showActionBar ?? this.showActionBar,
      fullScreenMode: fullScreenMode ?? this.fullScreenMode,
      tabletLayoutMode: tabletLayoutMode ?? this.tabletLayoutMode,
      highPrecision: highPrecision ?? this.highPrecision,
      angleUnit: angleUnit ?? this.angleUnit,
      decimalPlaces: decimalPlaces ?? this.decimalPlaces,
      roundingBehavior: roundingBehavior ?? this.roundingBehavior,
      resultDisplayFormat: resultDisplayFormat ?? this.resultDisplayFormat,
      displayCurrencyCode: displayCurrencyCode ?? this.displayCurrencyCode,
      dateFormat: dateFormat ?? this.dateFormat,
      resultAlignment: resultAlignment ?? this.resultAlignment,
      fixDecimalPlaces: fixDecimalPlaces ?? this.fixDecimalPlaces,
      lineRefSymbol: lineRefSymbol ?? this.lineRefSymbol,
      subtotalKeyword: subtotalKeyword ?? this.subtotalKeyword,
      useCurrencyConverter: useCurrencyConverter ?? this.useCurrencyConverter,
      resultDialogConfig: resultDialogConfig ?? this.resultDialogConfig,
      taxRate: taxRate ?? this.taxRate,
      taxDecimalPlaces: taxDecimalPlaces ?? this.taxDecimalPlaces,
      taxRoundingBehavior: taxRoundingBehavior ?? this.taxRoundingBehavior,
      fontFamily: fontFamily ?? this.fontFamily,
      textSize: textSize ?? this.textSize,
      lineNoTextSize: lineNoTextSize ?? this.lineNoTextSize,
      resultTextSize: resultTextSize ?? this.resultTextSize,
      totalTextSize: totalTextSize ?? this.totalTextSize,
      showLineNumbers: showLineNumbers ?? this.showLineNumbers,
      showRuledLine: showRuledLine ?? this.showRuledLine,
      caretRowHighlighting: caretRowHighlighting ?? this.caretRowHighlighting,
      insertSmartSpaces: insertSmartSpaces ?? this.insertSmartSpaces,
      boldEditorText: boldEditorText ?? this.boldEditorText,
      voiceLocaleId: voiceLocaleId ?? this.voiceLocaleId,
      exportIncludeDate: exportIncludeDate ?? this.exportIncludeDate,
      exportBusinessHeader:
          exportBusinessHeader ?? this.exportBusinessHeader,
      whatsAppSharePreference:
          whatsAppSharePreference ?? this.whatsAppSharePreference,
      keyArrangement: keyArrangement ?? this.keyArrangement,
      buttonTextSize: buttonTextSize ?? this.buttonTextSize,
      vibrateOnTouch: vibrateOnTouch ?? this.vibrateOnTouch,
      playSoundOnTouch: playSoundOnTouch ?? this.playSoundOnTouch,
      subButtonCaption: subButtonCaption ?? this.subButtonCaption,
      subButtonInputMethod: subButtonInputMethod ?? this.subButtonInputMethod,
      usePopupKeypad: usePopupKeypad ?? this.usePopupKeypad,
      fitHeightToSoftKeyboard:
          fitHeightToSoftKeyboard ?? this.fitHeightToSoftKeyboard,
      keypadHeightPercent: keypadHeightPercent ?? this.keypadHeightPercent,
      keypadMenuSize: keypadMenuSize ?? this.keypadMenuSize,
      ellipsizeLongFilename:
          ellipsizeLongFilename ?? this.ellipsizeLongFilename,
      maxDrafts: maxDrafts ?? this.maxDrafts,
      floatingWidgetEnabled:
          floatingWidgetEnabled ?? this.floatingWidgetEnabled,
      floatingWidgetOpacity:
          floatingWidgetOpacity ?? this.floatingWidgetOpacity,
      passcodeEnabled: passcodeEnabled ?? this.passcodeEnabled,
      passcode: passcode ?? this.passcode,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      googleDriveAutoBackup:
          googleDriveAutoBackup ?? this.googleDriveAutoBackup,
      googleDriveIncludeSettings:
          googleDriveIncludeSettings ?? this.googleDriveIncludeSettings,
      googleDriveCustomClientId:
          googleDriveCustomClientId ?? this.googleDriveCustomClientId,
      appThemeMode: appThemeMode ?? this.appThemeMode,
      lightTheme: lightTheme ?? this.lightTheme,
      darkTheme: darkTheme ?? this.darkTheme,
    );
  }

  Map<String, dynamic> toJson() => {
        'noScreenTimeout': noScreenTimeout,
        'showActionBar': showActionBar,
        'fullScreenMode': fullScreenMode,
        'tabletLayoutMode': tabletLayoutMode.index,
        'highPrecision': highPrecision,
        'angleUnit': angleUnit.index,
        'decimalPlaces': decimalPlaces,
        'roundingBehavior': roundingBehavior.index,
        'resultDisplayFormat': resultDisplayFormat.index,
        'displayCurrencyCode': displayCurrencyCode,
        'dateFormat': dateFormat,
        'resultAlignment': resultAlignment.index,
        'fixDecimalPlaces': fixDecimalPlaces,
        'lineRefSymbol': lineRefSymbol,
        'subtotalKeyword': subtotalKeyword,
        'useCurrencyConverter': useCurrencyConverter,
        'resultDialogConfig': resultDialogConfig.toJson(),
        'taxRate': taxRate,
        'taxDecimalPlaces': taxDecimalPlaces,
        'taxRoundingBehavior': taxRoundingBehavior.index,
        'fontFamily': fontFamily,
        'textSize': textSize,
        'lineNoTextSize': lineNoTextSize,
        'resultTextSize': resultTextSize,
        'totalTextSize': totalTextSize,
        'showLineNumbers': showLineNumbers,
        'showRuledLine': showRuledLine,
        'caretRowHighlighting': caretRowHighlighting,
        'insertSmartSpaces': insertSmartSpaces,
        'boldEditorText': boldEditorText,
        'voiceLocaleId': voiceLocaleId,
        'exportIncludeDate': exportIncludeDate,
        'exportBusinessHeader': exportBusinessHeader,
        'whatsAppSharePreference': whatsAppSharePreference.index,
        'keyArrangement': keyArrangement.index,
        'buttonTextSize': buttonTextSize.index,
        'vibrateOnTouch': vibrateOnTouch,
        'playSoundOnTouch': playSoundOnTouch,
        'subButtonCaption': subButtonCaption.index,
        'subButtonInputMethod': subButtonInputMethod.index,
        'usePopupKeypad': usePopupKeypad,
        'fitHeightToSoftKeyboard': fitHeightToSoftKeyboard,
        'keypadHeightPercent': keypadHeightPercent,
        'keypadMenuSize': keypadMenuSize.index,
        'ellipsizeLongFilename': ellipsizeLongFilename,
        'maxDrafts': maxDrafts,
        'floatingWidgetEnabled': floatingWidgetEnabled,
        'floatingWidgetOpacity': floatingWidgetOpacity,
        'passcodeEnabled': passcodeEnabled,
        'passcode': passcode,
        'biometricEnabled': biometricEnabled,
        'googleDriveAutoBackup': googleDriveAutoBackup,
        'googleDriveIncludeSettings': googleDriveIncludeSettings,
        'googleDriveCustomClientId': googleDriveCustomClientId,
        'appThemeMode': appThemeMode.index,
        'lightTheme': lightTheme.toJson(),
        'darkTheme': darkTheme.toJson(),
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    T enumVal<T extends Enum>(List<T> values, dynamic raw, T def) {
      if (raw is int && raw >= 0 && raw < values.length) return values[raw];
      return def;
    }

    return AppSettings(
      noScreenTimeout: json['noScreenTimeout'] as bool? ?? false,
      showActionBar: json['showActionBar'] as bool? ?? true,
      fullScreenMode: json['fullScreenMode'] as bool? ?? false,
      tabletLayoutMode: enumVal(TabletLayoutMode.values,
          json['tabletLayoutMode'], TabletLayoutMode.auto),
      highPrecision: json['highPrecision'] as bool? ?? false,
      angleUnit: enumVal(AngleUnit.values, json['angleUnit'], AngleUnit.radians),
      decimalPlaces: json['decimalPlaces'] as int? ?? 2,
      roundingBehavior: enumVal(RoundingBehavior.values,
          json['roundingBehavior'], RoundingBehavior.halfUp),
      resultDisplayFormat: enumVal(
          ResultDisplayFormat.values,
          json['resultDisplayFormat'],
          json.containsKey('displayCurrencyCode')
              ? ResultDisplayFormat.commaDot
              : ResultDisplayFormat.indianCommaDot),
      displayCurrencyCode: json['displayCurrencyCode'] as String? ?? 'INR',
      dateFormat: json['dateFormat'] as String? ?? 'yyyy/MM/dd',
      resultAlignment: enumVal(ResultAlignment.values,
          json['resultAlignment'], ResultAlignment.right),
      fixDecimalPlaces: json['fixDecimalPlaces'] as bool? ?? false,
      lineRefSymbol: json['lineRefSymbol'] as String? ?? '\$',
      subtotalKeyword: json['subtotalKeyword'] as String? ?? 'Subtotal',
      useCurrencyConverter: json['useCurrencyConverter'] as bool? ?? true,
      resultDialogConfig: json['resultDialogConfig'] is Map<String, dynamic>
          ? ResultDialogConfig.fromJson(
              json['resultDialogConfig'] as Map<String, dynamic>)
          : const ResultDialogConfig(),
      taxRate: (json['taxRate'] as num?)?.toDouble() ?? 8.0,
      taxDecimalPlaces: json['taxDecimalPlaces'] as int? ?? 0,
      taxRoundingBehavior: enumVal(RoundingBehavior.values,
          json['taxRoundingBehavior'], RoundingBehavior.halfUp),
      fontFamily: json['fontFamily'] as String? ?? 'Sans',
      textSize: (json['textSize'] as num?)?.toDouble() ?? 16.0,
      lineNoTextSize: (json['lineNoTextSize'] as num?)?.toDouble() ?? 15.0,
      resultTextSize: (json['resultTextSize'] as num?)?.toDouble() ?? 16.0,
      totalTextSize: (json['totalTextSize'] as num?)?.toDouble() ?? 16.0,
      showLineNumbers: json['showLineNumbers'] as bool? ?? true,
      showRuledLine: json['showRuledLine'] as bool? ?? false,
      caretRowHighlighting: json['caretRowHighlighting'] as bool? ?? true,
      insertSmartSpaces: json['insertSmartSpaces'] as bool? ?? true,
      boldEditorText: json['boldEditorText'] as bool? ?? false,
      voiceLocaleId: json['voiceLocaleId'] as String? ?? '',
      exportIncludeDate: json['exportIncludeDate'] as bool? ?? true,
      exportBusinessHeader: json['exportBusinessHeader'] as String? ?? '',
      whatsAppSharePreference: enumVal(
          WhatsAppSharePreference.values,
          json['whatsAppSharePreference'],
          WhatsAppSharePreference.image),
      keyArrangement: enumVal(KeyArrangement.values, json['keyArrangement'],
          KeyArrangement.calculator),
      buttonTextSize: enumVal(KeypadButtonSize.values, json['buttonTextSize'],
          KeypadButtonSize.medium),
      vibrateOnTouch: json['vibrateOnTouch'] as bool? ?? true,
      playSoundOnTouch: json['playSoundOnTouch'] as bool? ?? true,
      subButtonCaption: enumVal(SubButtonCaption.values,
          json['subButtonCaption'], SubButtonCaption.ellipsis),
      subButtonInputMethod: enumVal(SubButtonInputMethod.values,
          json['subButtonInputMethod'], SubButtonInputMethod.longTap),
      usePopupKeypad: json['usePopupKeypad'] as bool? ?? true,
      fitHeightToSoftKeyboard:
          json['fitHeightToSoftKeyboard'] as bool? ?? true,
      keypadHeightPercent:
          (json['keypadHeightPercent'] as num?)?.toDouble() ?? 43.0,
      keypadMenuSize: enumVal(KeypadButtonSize.values, json['keypadMenuSize'],
          KeypadButtonSize.medium),
      ellipsizeLongFilename: json['ellipsizeLongFilename'] as bool? ?? true,
      maxDrafts: json['maxDrafts'] as int? ?? 50,
      floatingWidgetEnabled: json['floatingWidgetEnabled'] as bool? ?? false,
      floatingWidgetOpacity:
          (json['floatingWidgetOpacity'] as num?)?.toDouble() ?? 0.85,
      passcodeEnabled: json['passcodeEnabled'] as bool? ?? false,
      passcode: json['passcode'] as String? ?? '',
      biometricEnabled: json['biometricEnabled'] as bool? ?? false,
      googleDriveAutoBackup: json['googleDriveAutoBackup'] as bool? ?? false,
      googleDriveIncludeSettings:
          json['googleDriveIncludeSettings'] as bool? ?? true,
      googleDriveCustomClientId:
          json['googleDriveCustomClientId'] as String? ?? '',
      appThemeMode: enumVal(
          AppThemeMode.values, json['appThemeMode'], AppThemeMode.light),
      lightTheme: json['lightTheme'] is Map<String, dynamic>
          ? CalcThemeColors.fromJson(
              json['lightTheme'] as Map<String, dynamic>,
              fallback: CalcThemePresets.iosTitanium)
          : CalcThemePresets.iosTitanium,
      darkTheme: json['darkTheme'] is Map<String, dynamic>
          ? CalcThemeColors.fromJson(json['darkTheme'] as Map<String, dynamic>,
              fallback: CalcThemePresets.iosObsidian)
          : CalcThemePresets.iosObsidian,
    );
  }
}
