import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krishcalc/main.dart';
import 'package:krishcalc/models/app_settings.dart';
import 'package:krishcalc/models/theme_presets.dart';
import 'package:krishcalc/state/app_controller.dart';
import 'package:krishcalc/ui/widgets/keypad_panel.dart';
import 'package:krishcalc/ui/widgets/result_detail_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Smart Calc phone layout: shopping sheet, keypads, converters, drawer & screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    expect(find.text('Smart Calc'), findsOneWidget);
    expect(find.text('123'), findsOneWidget);
    expect(find.text('ABC'), findsOneWidget);

    // Verify dynamic line serial numbers: only line 1 appears initially,
    // and moving to next line reveals line 2 automatically.
    expect(const AppSettings().playSoundOnTouch, isTrue);
    expect(find.text('1'), findsWidgets);
    expect(find.text('2'), findsOneWidget); // only keypad '2', not line 2 gutter yet
    await tester.enterText(find.byType(TextField).first, '100\n200');
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNWidgets(2)); // keypad '2' + line 2 serial number
    expect(find.text('3'), findsOneWidget); // only keypad '3', not line 3 gutter

    // Enter Play Store shopping comparison directly in the editor
    await tester.enterText(
      find.byType(TextField).first,
      'Amazon\n\$4.99 * 10packs\n\neBay\n\$4.29 * 10packs + \$5.9(shipping)\n\nAlibaba\n\$4.1 * 10packs + \$8(shipping)',
    );
    await tester.pumpAndSettle();

    expect(find.text('49.9'), findsOneWidget);
    expect(find.text('48.8'), findsOneWidget);
    expect(find.text('49'), findsOneWidget);
    expect(find.text('Total: 147.7'), findsOneWidget);

    // Tap Total to open ResultDetailDialog
    await tester.tap(find.text('Total: 147.7'));
    await tester.pumpAndSettle();
    expect(find.byType(ResultDetailDialog), findsOneWidget);
    expect(find.textContaining('Decimal'), findsOneWidget);
    expect(find.textContaining('Hex'), findsOneWidget);
    expect(find.textContaining('Binary'), findsOneWidget);
    expect(find.textContaining('Tax included'), findsOneWidget);
    expect(find.textContaining('Tax excluded'), findsOneWidget);

    // Dismiss dialog
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Swipe through Keypad pages: Mathematical -> Bitwise -> Currency -> Unit -> User Lists
    final pageView = find.descendant(
      of: find.byType(KeypadPanel),
      matching: find.byType(PageView),
    );
    await tester.drag(pageView, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('sin'), findsOneWidget);

    await tester.drag(pageView, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('xor'), findsOneWidget);

    await tester.drag(pageView, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('EUR'), findsOneWidget);

    await tester.drag(pageView, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('Length/Distance'), findsOneWidget);

    await tester.drag(pageView, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('Quick Tax & Tips'), findsOneWidget);

    // Open navigation drawer & toggle Dark Mode
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.text('New File'), findsOneWidget);
    expect(find.text('Format expression'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.dark_mode));
    await tester.pumpAndSettle();

    // Navigate to Settings -> Appearance Settings
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Application Settings'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    await tester.tap(find.text('Appearance Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Theme Preset'), findsOneWidget);

    // Back to Settings -> Keypad Settings -> Customize Keypad
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keypad Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize Keypad'));
    await tester.pumpAndSettle();
    expect(find.text('Numeric Keypad'), findsOneWidget);

    // Back to Settings -> User extensions
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('User extensions'));
    await tester.pumpAndSettle();
    expect(find.text('Constants'), findsOneWidget);
    expect(find.text('Functions'), findsOneWidget);
  });

  testWidgets('Smart Calc tablet 10x4 layout renders without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // Verify 10-column tablet keypad shows digits + trig + bitwise simultaneously
    expect(find.text('sin'), findsOneWidget);
    expect(find.text('and'), findsOneWidget);
    expect(find.text('sum'), findsOneWidget);
    expect(find.descendant(of: find.byType(KeypadPanel), matching: find.text('7')),
        findsOneWidget);
  });

  testWidgets('Smart Calc ABC text keyboard mode types text and switches back to 123',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // Switch to ABC mode; in test/headless environment without soft IME insets,
    // Smart Calc reveals the built-in QWERTY keyboard after 350ms.
    await tester.tap(find.text('ABC'));
    await tester.pumpAndSettle(const Duration(milliseconds: 450));

    expect(find.text('q'), findsOneWidget);
    expect(find.text('space'), findsOneWidget);

    await tester.tap(find.text('t'));
    await tester.tap(find.text('a'));
    await tester.tap(find.text('x'));
    await tester.tap(find.text(':'));
    await tester.tap(find.text('space'));
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(find.byType(TextField).first);
    expect(tf.controller?.text, 'tax: ');

    // Switch back to 123 mode
    await tester.tap(find.text('123'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(KeypadPanel), matching: find.text('7')),
        findsOneWidget);
  });

  testWidgets(
      'Bright mode New File + icon contrast and empty-file/form validation errors',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // 1. Verify top '+' New File icon in bright mode uses crisp dark actionBarText
    final addIconFinder = find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.add_circle_outline),
    );
    expect(addIconFinder, findsOneWidget);
    final addIcon = tester.widget<Icon>(addIconFinder);
    expect(addIcon.color, Color(CalcThemePresets.iosTitanium.actionBarText));
    expect(
      addIcon.color,
      isNot(Color(CalcThemePresets.iosTitanium.actionBarBg)),
    );

    // Verify all theme presets produce contrasting readableAccent & foreground
    for (final preset in CalcThemePresets.allPresets) {
      final accentLum = preset.readableAccent.computeLuminance();
      final surfaceLum = preset.isDark ? 0.05 : 1.0;
      expect((accentLum - surfaceLum).abs(), greaterThan(0.15),
          reason: 'Accent for ${preset.presetName} must contrast with surface');
      expect(preset.readableAccentForeground,
          isNot(preset.readableAccent));
    }

    // 2. Saving empty note refuses to save and shows Empty File error dialog
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    expect(find.text('Empty File'), findsOneWidget);
    expect(
      find.text(
          'Cannot save a file with empty data. Please enter calculations or notes first.'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // 3. Enter text -> Save dialog rejects blank File Name with inline error
    await tester.enterText(find.byType(TextField).first, '100 + 25');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    expect(find.text('Save Note'), findsOneWidget);
    final fileNameField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fileNameField, '   ');
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a file name'), findsOneWidget);
    expect(find.text('Save Note'), findsOneWidget);

    // 4. Browse to Files -> New Folder with empty name shows inline error
    await tester.tap(find.text('BROWSE FILES'));
    await tester.pumpAndSettle();
    expect(find.text('Files & History'), findsOneWidget);
    await tester.tap(find.byTooltip('New Folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE'));
    await tester.pumpAndSettle();
    expect(find.text('Folder name cannot be empty'), findsOneWidget);
    await tester.tap(find.text('CANCEL'));
    await tester.pumpAndSettle();
  });

  test('AppController refuses saving empty note or blank title', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController();
    await controller.init();

    await expectLater(
      () => controller.saveCurrentAsFile('EmptyTest'),
      throwsA(isA<FormatException>()),
    );
    expect(controller.activeFiles, isEmpty);

    controller.updateText('2 + 2');
    await expectLater(
      () => controller.saveCurrentAsFile('   '),
      throwsA(isA<FormatException>()),
    );
    expect(controller.activeFiles, isEmpty);

    final saved = await controller.saveCurrentAsFile('Valid Note');
    expect(saved.title, 'Valid Note');
    expect(controller.activeFiles.length, 1);
  });
}
