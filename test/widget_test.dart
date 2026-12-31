import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krishcalc/engine/calc_engine.dart';
import 'package:krishcalc/engine/currency_converter.dart';
import 'package:krishcalc/main.dart';
import 'package:krishcalc/models/app_settings.dart';
import 'package:krishcalc/models/note_models.dart';
import 'package:krishcalc/models/theme_presets.dart';
import 'package:krishcalc/services/note_export_service.dart';
import 'package:krishcalc/services/storage_service.dart';
import 'package:krishcalc/services/voice_number_normalizer.dart';
import 'package:krishcalc/services/voice_service.dart';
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

    expect(find.text('₹49.9'), findsOneWidget);
    expect(find.text('₹48.8'), findsOneWidget);
    expect(find.text('₹49'), findsOneWidget);
    expect(find.text('Total: ₹147.7'), findsOneWidget);

    // Tap Total to open ResultDetailDialog
    await tester.tap(find.text('Total: ₹147.7'));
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
    await tester.scrollUntilVisible(
      find.text('Settings'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('main_navigation_drawer')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Application Settings'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 200);
    expect(find.text('Privacy Policy'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 500));
    await tester.pumpAndSettle();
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

  test('VoiceMathFormatter converts spoken math phrases while preserving prose',
      () {
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('200 plus 50'),
      '200 + 50',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('1000 plus 18 percent'),
      '1000 + 18%',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText(
          '50 times 4 divided by 2 minus 10'),
      '50 * 4 / 2 - 10',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText(
          'milk 65 new line bread 45 new line tax equals 10'),
      'milk 65\nbread 45\ntax = 10',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('dinner for friends to share'),
      'dinner for friends to share',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('500 into 3 by 2'),
      '500 * 3 / 2',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('sum(10 kama 20 comma 30)'),
      'sum(10, 20, 30)',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('5 less than 10'),
      '5 < 10',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('10 greater than 5'),
      '10 > 5',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('into'),
      '*',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('by'),
      '/',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('kama.'),
      ',',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('less than'),
      '<',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('paid by card and went into shop'),
      'paid by card and went into shop',
    );
  });

  test('SavedNoteFile & DraftNote persist attached voice memos across save/open',
      () async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController();
    await controller.init();

    final memo = VoiceMemoAttachment(
      id: 'memo_1',
      filePath: '/data/user/0/com.krish.calc/files/voice_notes/voice_1.m4a',
      title: 'Grocery Voice',
      durationMs: 4200,
      createdAt: DateTime(2026, 12, 21, 13, 0),
    );

    controller.updateText('Milk 60 + Eggs 40');
    await controller.addVoiceMemo(memo);
    final saved = await controller.saveCurrentAsFile('Market List');
    expect(saved.voiceMemos.length, 1);
    expect(saved.voiceMemos.first.title, 'Grocery Voice');
    expect(saved.history.first.voiceMemos.length, 1);

    // JSON round-trip and backward compatibility
    final decoded = SavedNoteFile.fromJson(saved.toJson());
    expect(decoded.voiceMemos.first.filePath, memo.filePath);
    expect(decoded.voiceMemos.first.formattedDuration, '0:04');
    final legacyFile = SavedNoteFile.fromJson({
      'id': 'legacy',
      'title': 'Legacy',
      'content': '1+1',
      'createdAt': DateTime(2026, 1, 1).toIso8601String(),
      'updatedAt': DateTime(2026, 1, 1).toIso8601String(),
    });
    expect(legacyFile.voiceMemos, isEmpty);

    // Creating a new file clears note & audio; reopening restores both
    await controller.newFile();
    expect(controller.currentText, isEmpty);
    expect(controller.currentVoiceMemos, isEmpty);

    await controller.openFile(saved);
    expect(controller.currentText, 'Milk 60 + Eggs 40');
    expect(controller.currentVoiceMemos.length, 1);
    expect(controller.currentVoiceMemos.first.title, 'Grocery Voice');
  });

  testWidgets(
      'Toolbar mic voice typing & record button save audio along with text note',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const voiceChannel = MethodChannel('com.krish.calc/voice');
    const platformChannel = MethodChannel('com.krish.calc/platform');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final recordedCalls = <String>[];
    final waCalls = <Map<dynamic, dynamic>>[];

    messenger.setMockMethodCallHandler(voiceChannel, (MethodCall call) async {
      recordedCalls.add(call.method);
      switch (call.method) {
        case 'startVoiceTyping':
          return {'started': true, 'mode': 'inline'};
        case 'stopVoiceTyping':
          return true;
        case 'startAudioRecording':
          return {'started': true, 'filePath': '/tmp/voice_test.m4a'};
        case 'stopAudioRecording':
          return {'filePath': '/tmp/voice_test.m4a', 'durationMs': 4100};
        case 'startAudioPlayback':
          return {'playing': true, 'durationMs': 4100};
        case 'stopAudioPlayback':
          return true;
        case 'deleteAudioFile':
          return true;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(platformChannel, (MethodCall call) async {
      if (call.method == 'shareToWhatsApp') {
        waCalls.add((call.arguments as Map).cast<dynamic, dynamic>());
        return 'whatsapp';
      }
      if (call.method == 'playClickSound') return true;
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(voiceChannel, null);
      messenger.setMockMethodCallHandler(platformChannel, null);
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // Verify Green Save Icon & Live Item Count Badge ('0' initially) after title
    final badgeText = find.descendant(
      of: find.byKey(const Key('line_item_count_badge')),
      matching: find.byType(Text),
    );
    expect(tester.widget<Text>(badgeText).data, '0');
    final saveIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('appbar_save_button')),
        matching: find.byIcon(Icons.save_rounded),
      ),
    );
    expect(saveIcon.color, const Color(0xFF1B9A3E));

    // Mic & Record buttons appear cleanly in the toolbar strip
    final micBtn = find.byKey(const Key('voice_typing_button'));
    final recBtn = find.byKey(const Key('voice_record_button'));
    expect(micBtn, findsOneWidget);
    expect(recBtn, findsOneWidget);

    // Tap Mic -> starts voice typing & shows listening banner
    await tester.tap(micBtn);
    await tester.pumpAndSettle();
    expect(recordedCalls, contains('startVoiceTyping'));
    expect(find.textContaining('Listening...'), findsOneWidget);

    // Deliver native speech recognition result -> inserts trailing space & updates item count to '2'
    await messenger.handlePlatformMessage(
      'com.krish.calc/voice',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('onVoiceTypingResult', {'text': '200 plus 50'}),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    final editorTf = tester.widget<TextField>(find.byType(TextField).first);
    expect(editorTf.controller?.text, '200 + 50 ');
    expect(editorTf.controller?.selection.baseOffset, '200 + 50 '.length);
    expect(find.text('Total: ₹250'), findsOneWidget);
    expect(tester.widget<Text>(badgeText).data, '2');

    // User immediately types another value (+ 25) -> live count increases to '3'
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('+')));
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('2')));
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('5')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹275'), findsOneWidget);
    expect(tester.widget<Text>(badgeText).data, '3');

    // Tap Record -> starts audio recording, then tap Save in recording banner
    await tester.tap(recBtn);
    await tester.pumpAndSettle();
    expect(recordedCalls, contains('startAudioRecording'));
    expect(find.textContaining('Recording voice note'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(recordedCalls, contains('stopAudioRecording'));
    expect(find.byKey(const Key('voice_memos_strip')), findsOneWidget);
    expect(find.text('Voice 1 • 0:04'), findsOneWidget);

    // Test Share to WhatsApp from Drawer -> Export menu
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(find.text('Share to WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Share to WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whatsapp_share_format_sheet')), findsOneWidget);
    expect(find.text('Send as Image (PNG)'), findsOneWidget);
    expect(find.text('Send as PDF'), findsOneWidget);
    await tester.tap(find.text('Send as Text'));
    await tester.pumpAndSettle();
    expect(waCalls.length, 1);
    expect(waCalls.first['text'].toString(), contains('Total: ₹275'));
    expect((waCalls.first['audioPaths'] as List), ['/tmp/voice_test.m4a']);

    // Save note -> indicates voice recording is included, and reopens with both text + audio
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    expect(
      find.text('Includes 1 attached voice recording(s)'),
      findsOneWidget,
    );
    final fileNameField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fileNameField, 'Voice Budget');
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();

    // Clear with New File -> voice memo strip disappears & count resets to '0'
    await tester.tap(find.byTooltip('New File'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voice_memos_strip')), findsNothing);
    expect(find.text('Total: ₹0'), findsOneWidget);
    expect(tester.widget<Text>(badgeText).data, '0');

    // Open Files & History -> Share to WhatsApp from saved file popup menu, then open file
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BROWSE FILES'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 audio'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share to WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whatsapp_share_format_sheet')), findsOneWidget);
    expect(find.text('Send as Image (PNG)'), findsOneWidget);
    expect(find.text('Send as PDF'), findsOneWidget);
    await tester.tap(find.text('Send as Text'));
    await tester.pumpAndSettle();
    expect(waCalls.length, 2);
    expect(waCalls.last['title'], 'Voice Budget');

    await tester.tap(find.text('Voice Budget'));
    await tester.pumpAndSettle();

    expect(find.text('Total: ₹275'), findsOneWidget);
    expect(find.text('Voice 1 • 0:04'), findsOneWidget);
    expect(tester.widget<Text>(badgeText).data, '3');
  });

  test('CalcEngine counts single-line item values accurately while typing', () {
    final engine = CalcEngine(CurrencyConverterEngine());
    const s = AppSettings();
    expect(engine.countLineItemValues('', settings: s), 0);
    expect(engine.countLineItemValues('50', settings: s), 1);
    expect(engine.countLineItemValues('50 + ', settings: s), 1);
    expect(engine.countLineItemValues('50 + 25 + 15', settings: s), 3);
    expect(
        engine.countLineItemValues('Rent 1,250 + Food 350 // ignore 99',
            settings: s),
        2);
    expect(engine.countLineItemValues('Subtotal', settings: s), 0);
  });

  testWidgets('Numeric keypad has delete/enter on top row and arrow keys on bottom row',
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

    final leftArrowY = tester.getCenter(find.byIcon(Icons.arrow_back)).dy;
    final rightArrowY = tester.getCenter(find.byIcon(Icons.arrow_forward)).dy;
    final backspaceY =
        tester.getCenter(find.byIcon(Icons.backspace_outlined)).dy;
    final enterY = tester.getCenter(find.byIcon(Icons.keyboard_return)).dy;
    final sevenY = tester.getCenter(find.text('7')).dy;
    final zeroY = tester
        .getCenter(find.descendant(
            of: find.byType(KeypadPanel), matching: find.text('0')))
        .dy;

    expect((backspaceY - sevenY).abs(), lessThan(4.0));
    expect((enterY - sevenY).abs(), lessThan(4.0));
    expect((leftArrowY - zeroY).abs(), lessThan(4.0));
    expect((rightArrowY - zeroY).abs(), lessThan(4.0));
    expect(backspaceY, lessThan(leftArrowY));
    expect(enterY, lessThan(rightArrowY));
  });

  test('VoiceNumberNormalizer & VoiceMathFormatter convert numbers across languages to digits', () {
    // English spoken numbers, compounds, decimals, scales, percentages & shorthands
    expect(VoiceMathFormatter.formatSpeechToNoteText('twenty five'), '25');
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('one hundred and twenty five'),
      '125',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('two thousand five hundred plus ten per cent'),
      '2500 + 10%',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('three point one four'),
      '3.14',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('one two three'),
      '123',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('two fifty'),
      '250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('2.5 lakh'),
      '250000',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('five thousand 250'),
      '5250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('milk one hundred and bread fifty'),
      'milk 100 and bread 50',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('buy a coffee and tea for two'),
      'buy a coffee and tea for 2',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('rent due five hundred'),
      'rent due 500',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('pay once twenty five cents'),
      'pay once 25 cents',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('deux cents'),
      '200',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('ciento once'),
      '111',
    );

    // Unicode native-script digits (Telugu, Devanagari, Tamil, Bengali, Arabic-Indic)
    expect(VoiceMathFormatter.formatSpeechToNoteText('౧౨౩ + ౪౫'), '123 + 45');
    expect(VoiceMathFormatter.formatSpeechToNoteText('१२३४'), '1234');
    expect(VoiceMathFormatter.formatSpeechToNoteText('௧௨௩'), '123');
    expect(VoiceMathFormatter.formatSpeechToNoteText('১২৩'), '123');
    expect(VoiceMathFormatter.formatSpeechToNoteText('١٢٣.٤٥'), '123.45');

    // Telugu
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('నూట ఇరవై అయిదు'),
      '125',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('రెండు వేల ఐదు వందల యాభై'),
      '2550',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('పాలు యాభై రూపాయలు'),
      'పాలు 50 రూపాయలు',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('సున్నా పాయింట్ ఏడు ఐదు'),
      '0.75',
    );

    // Hindi / Marathi
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('दो सौ पच्चीस'),
      '225',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('पांच हज़ार दो सौ पचास'),
      '5250',
    );

    // Tamil, Kannada, Malayalam, Bengali, Gujarati
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('இருநூற்று ஐம்பது'),
      '250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('ಇನ್ನೂರ ಐವತ್ತು'),
      '250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('ഇരുന്നൂറ്റി അമ്പത്'),
      '250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('একশ পঁচিশ'),
      '125',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('સો પચાસ'),
      '150',
    );

    // Spanish, French, German, Arabic & CJK
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('treinta y cinco'),
      '35',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('vingt et un'),
      '21',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('soixante et onze'),
      '71',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('quatre-vingt-cinq'),
      '85',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('fünfundzwanzig'),
      '25',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('zweihundert'),
      '200',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('خمسة و عشرون'),
      '25',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('خمسة وعشرون'),
      '25',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('مائة و خمسة و عشرون'),
      '125',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('二百五十'),
      '250',
    );
    expect(
      VoiceMathFormatter.formatSpeechToNoteText('一万二千'),
      '12000',
    );

    // ASR n-best candidate selection fallback for any other world language
    expect(
      VoiceNumberNormalizer.selectBestCandidate(['이십오', '25']),
      '25',
    );
    expect(
      VoiceNumberNormalizer.selectBestCandidate(['dwadzieścia pięć', '25']),
      '25',
    );
    // Avoid overriding ambiguous English prose homophones
    expect(
      VoiceNumberNormalizer.selectBestCandidate(['for', '4']),
      'for',
    );
  });

  testWidgets('Wide desktop/web layout frames Smart Calc cleanly at 1280x800 without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    expect(find.text('Smart Calc'), findsOneWidget);
    expect(find.byKey(const Key('line_item_count_badge')), findsOneWidget);
    expect(find.text('Total: ₹0'), findsOneWidget);
    final scaffoldRect = tester.getRect(find.byType(Scaffold).first);
    expect(scaffoldRect.width, lessThanOrEqualTo(1002.0));
  });

  testWidgets('Enter key handles touch jitter and hardware NumpadEnter/initial Enter cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // 1. Hardware Enter without clicking the TextField first focuses & inserts newline.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    TextField editor = tester.widget<TextField>(find.byType(TextField).first);
    expect(editor.controller!.text, '\n');

    // 2. Touch jitter exceeding kTouchSlop on the on-screen ↵ key still inserts newline.
    final enterFinder = find.byIcon(Icons.keyboard_return).first;
    final enterCenter = tester.getCenter(enterFinder);
    final gesture = await tester.startGesture(enterCenter);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(0, 8)); // crosses 18px touch slop cleanly
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(0, -14)); // net drag remains inside swipe band
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();

    editor = tester.widget<TextField>(find.byType(TextField).first);
    expect(editor.controller!.text, '\n\n');

    // 3. Hardware NumpadEnter inserts newline cleanly too (including when logicalKey
    // reports enter alongside PhysicalKeyboardKey.numpadEnter).
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
    await tester.pumpAndSettle();
    editor = tester.widget<TextField>(find.byType(TextField).first);
    expect(editor.controller!.text, '\n\n\n');

    await simulateKeyDownEvent(
      LogicalKeyboardKey.enter,
      physicalKey: PhysicalKeyboardKey.numpadEnter,
    );
    await simulateKeyUpEvent(
      LogicalKeyboardKey.enter,
      physicalKey: PhysicalKeyboardKey.numpadEnter,
    );
    await tester.pumpAndSettle();
    editor = tester.widget<TextField>(find.byType(TextField).first);
    expect(editor.controller!.text, '\n\n\n\n');
  });

  testWidgets('Mobile long line wrapping keeps single serial number and aligns next line under text scaling',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(1.35),
        ),
        child: KrishCalcApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Long single line with bold keyword & many characters before pressing Enter:
    // must wrap visually across multiple rows while only serial number '1' exists.
    const longLine1 =
        'total_groceries_budget_alpha_beta_gamma = 120 + 240 + 360 + 480';
    await tester.enterText(find.byType(TextField).first, longLine1);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsNWidgets(2)); // keypad '1' + line 1 serial number
    expect(find.text('2'), findsOneWidget); // only keypad '2', NO serial number '2'

    // Now add line 2 and verify line 2 serial number sits below ALL wrapped rows of line 1.
    await tester.enterText(find.byType(TextField).first, '$longLine1\n55');
    await tester.pumpAndSettle();

    expect(find.text('2'), findsNWidgets(2)); // keypad '2' + line 2 serial number
    final line1Finder = find.text('1').first;
    final line2Finder = find.text('2').first;
    final y1 = tester.getTopLeft(line1Finder).dy;
    final y2 = tester.getTopLeft(line2Finder).dy;
    // At 1.35x text scaling on 360px width, line 1 wraps >= 2 rows (> 60px tall).
    expect(y2 - y1, greaterThan(60.0));
  });

  testWidgets('Repeated Enter presses on mobile viewport scroll sheet to keep new line visible',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final enterBtn = find.byIcon(Icons.keyboard_return).first;
    for (int i = 0; i < 20; i++) {
      await tester.tap(enterBtn);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final editor = tester.widget<TextField>(find.byType(TextField).first);
    expect(editor.controller!.text.split('\n').length, 21);
    final scrollable = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView).first,
    );
    expect(scrollable.controller!.hasClients, isTrue);
    expect(
      scrollable.controller!.position.maxScrollExtent,
      greaterThan(0.0),
    );
    expect(scrollable.controller!.offset, greaterThan(0.0));
  });

  testWidgets('Empty lines omit serial numbers without breaking sequence',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final gutter = find.byKey(const Key('sheet_gutter_stack'));
    Finder gutterNum(String n) =>
        find.descendant(of: gutter, matching: find.text(n));

    // Blank sheet on startup -> NO serial number '1' in gutter.
    expect(gutterNum('1'), findsNothing);

    // Trailing newline with empty line 2 -> only line 1 gets '1', NO '2' yet.
    await tester.enterText(find.byType(TextField).first, '100\n');
    await tester.pumpAndSettle();
    expect(gutterNum('1'), findsOneWidget);
    expect(gutterNum('2'), findsNothing);

    // Blank middle spacer lines omit serial numbers while keeping sequence continuous (1, 2, 3...).
    await tester.enterText(find.byType(TextField).first, '100\n   \n200');
    await tester.pumpAndSettle();
    expect(gutterNum('1'), findsOneWidget);
    expect(gutterNum('2'), findsOneWidget);
    expect(gutterNum('3'), findsNothing);

    // Multi-gap note matches continuous serials 1, 2, 3, 4, 5.
    await tester.enterText(
      find.byType(TextField).first,
      'a 5*500\nb 3*400\nc 4*250\n\nhrish\n\n\nddfg',
    );
    await tester.pumpAndSettle();
    for (final n in ['1', '2', '3', '4', '5']) {
      expect(gutterNum(n), findsOneWidget);
    }
    expect(gutterNum('6'), findsNothing);
    expect(gutterNum('8'), findsNothing);
  });

  testWidgets('Bold text while typing toggles live from toolbar and Editor Settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final boldBtn = find.byKey(const Key('bold_text_toggle_btn'));
    expect(boldBtn, findsOneWidget);

    var tf = tester.widget<TextField>(find.byType(TextField).first);
    expect(tf.style?.fontWeight, isNull);

    await tester.tap(boldBtn);
    await tester.pumpAndSettle();

    tf = tester.widget<TextField>(find.byType(TextField).first);
    expect(tf.style?.fontWeight, FontWeight.w700);

    // Check Editor Settings syncs the switch state
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editor Settings'));
    await tester.pumpAndSettle();

    final boldSwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Bold text while typing'),
    );
    expect(boldSwitch.value, isTrue);

    // Verify JSON round-trip persistence
    const sampleSettings = AppSettings(boldEditorText: true);
    final restored = AppSettings.fromJson(sampleSettings.toJson());
    expect(restored.boldEditorText, isTrue);
  });

  testWidgets('Android bold text + text scaling keeps 4-row wrapped lines and results aligned',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(360, 780),
          boldText: true,
          textScaler: TextScaler.linear(1.2),
        ),
        child: KrishCalcApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Smart Calc'), findsOneWidget);

    const expr1 =
        '1.5 + 2 + 3.8 + 4.4 + 3.8 + 4.67 + 2.6 + 2.7 + 4.7 + 2.6 + 3.6 + 4.9 + 5.04';
    await tester.enterText(
      find.byType(TextField).first,
      '$expr1\n1832120 / 46.31\n1754980 / 46.31',
    );
    await tester.pumpAndSettle();

    final gutter = find.byKey(const Key('sheet_gutter_stack'));
    final line1Finder = find.descendant(of: gutter, matching: find.text('1'));
    final line2Finder = find.descendant(of: gutter, matching: find.text('2'));
    final line3Finder = find.descendant(of: gutter, matching: find.text('3'));

    expect(line1Finder, findsOneWidget);
    expect(line2Finder, findsOneWidget);
    expect(line3Finder, findsOneWidget);
    expect(find.text('₹46.31'), findsOneWidget);
    expect(find.text('₹39,562.08'), findsOneWidget);
    expect(find.text('₹37,896.35'), findsOneWidget);
    expect(find.text('Total: ₹77,504.74'), findsOneWidget);

    final y1 = tester.getTopLeft(line1Finder).dy;
    final y2 = tester.getTopLeft(line2Finder).dy;
    final y3 = tester.getTopLeft(line3Finder).dy;
    final res3Y = tester.getTopLeft(find.text('₹37,896.35')).dy;

    // Line 1 wraps across multiple rows, pushing '2' cleanly below all wrapped rows.
    expect(y2 - y1, greaterThan(70.0));
    expect(y3 - y2, greaterThan(20.0));
    // Line 3 result stays aligned on the same row as serial number '3'.
    expect((res3Y - y3).abs(), lessThan(8.0));
  });

  testWidgets('NoteExportService builds valid PNG/PDF and Export sheet shows Image & PDF options',
      (WidgetTester tester) async {
    List<int> decodePackBitsRle(Uint8List bytes) {
      final out = <int>[];
      int i = 0;
      while (i < bytes.length) {
        final hdr = bytes[i++];
        if (hdr == 128) break;
        if (hdr < 128) {
          final cnt = hdr + 1;
          out.addAll(bytes.sublist(i, i + cnt));
          i += cnt;
        } else {
          final rep = 257 - hdr;
          final val = bytes[i++];
          for (int r = 0; r < rep; r++) {
            out.add(val);
          }
        }
      }
      return out;
    }

    // 1. PackBits RLE encode/decode round-trip check
    final rawSample = Uint8List.fromList([
      255, 255, 255, 255, 255, 10, 20, 30, 40, 0, 0, 0, 0, 200,
    ]);
    final encoded = NoteExportService.packBitsRleEncode(rawSample);
    expect(Uint8List.fromList(decodePackBitsRle(encoded)), rawSample);

    // 2. Render PNG and multi-page-capable PDF via real raster binding (runAsync)
    final engine = CalcEngine(CurrencyConverterEngine());
    const settings = AppSettings();
    const noteText = '100 + 25\n\n200 * 2';
    final eval = engine.evaluateSheet(text: noteText, settings: settings);

    late Uint8List pngBytes;
    late Uint8List pdfBytes;
    await tester.runAsync(() async {
      pngBytes = await NoteExportService.renderNoteAsPngBytes(
        title: 'Test Budget',
        noteText: noteText,
        evalResult: eval,
        settings: settings,
        theme: CalcThemePresets.iosTitanium,
        calcEngine: engine,
      );
      pdfBytes = await NoteExportService.renderNoteAsPdfBytes(
        title: 'Test Budget',
        noteText: noteText,
        evalResult: eval,
        settings: settings,
        calcEngine: engine,
      );
    });
    expect(pngBytes.length, greaterThan(500));
    expect(pngBytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);

    final pdfHeader = latin1.decode(pdfBytes.sublist(0, 8));
    final pdfTail = latin1.decode(pdfBytes.sublist(pdfBytes.length - 8));
    final pdfAscii = latin1.decode(pdfBytes);
    expect(pdfHeader, startsWith('%PDF-1.4'));
    expect(pdfTail, contains('%%EOF'));
    expect(pdfAscii, contains('/Filter /RunLengthDecode'));

    // Verify PDF Grand Total card renders directly below the table (y ~ 335..415)
    // and NOT at the bottom of the 1403px A4 page (y ~ 1220..1340).
    final rleMarker = pdfAscii.indexOf('/Filter /RunLengthDecode');
    expect(rleMarker, isNonNegative);
    const streamMarker = '>>\nstream\n';
    final streamStart =
        pdfAscii.indexOf(streamMarker, rleMarker) + streamMarker.length;
    final streamEnd = pdfAscii.indexOf('\nendstream', streamStart);
    final rgb = decodePackBitsRle(pdfBytes.sublist(streamStart, streamEnd));
    expect(rgb.length, 992 * 1403 * 3);
    int tintedRowsInRange(int yStart, int yEnd) {
      int count = 0;
      for (int y = yStart; y <= yEnd; y++) {
        int tintedPx = 0;
        for (int x = 80; x < 910; x += 4) {
          final off = (y * 992 + x) * 3;
          final r = rgb[off];
          final b = rgb[off + 2];
          if (r >= 235 && r - b >= 14) {
            tintedPx++;
          }
        }
        if (tintedPx > 150) count++;
      }
      return count;
    }

    expect(tintedRowsInRange(295, 405), greaterThan(35));
    expect(tintedRowsInRange(1220, 1340), 0);
    // Top header card must NOT contain orange Total pill fill rows (top 48..136).
    expect(tintedRowsInRange(48, 136), 0);

    // Verify default 2-decimal rounding & legacy 7-decimal settings migration
    expect(const AppSettings().decimalPlaces, 2);
    expect(AppSettings.fromJson(const {}).decimalPlaces, 2);
    SharedPreferences.setMockInitialValues({
      'krishcalc_settings_v1': jsonEncode({'decimalPlaces': 7}),
    });
    final migratedSnap = await StorageService().loadAll();
    expect(migratedSnap.settings.decimalPlaces, 2);

    // 3. Export menu UI shows Share as Image (PNG) and Share as PDF
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '100 + 50');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(find.text('Share as Image (PNG)'), findsOneWidget);
    expect(find.text('Share as PDF'), findsOneWidget);
    expect(find.byTooltip('Share Image to WhatsApp'), findsOneWidget);
    expect(find.byTooltip('Share PDF to WhatsApp'), findsOneWidget);

    // 4. Tapping 'Share to WhatsApp' presents Text, Image (PNG), and PDF options
    await tester.tap(find.text('Share to WhatsApp'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('whatsapp_share_format_sheet')), findsOneWidget);
    expect(find.text('Send as Text'), findsOneWidget);
    expect(find.text('Send as Image (PNG)'), findsOneWidget);
    expect(find.text('Send as PDF'), findsOneWidget);

    // 5. Selecting Image opens Export Print Preview sheet with header & date options
    await tester.tap(find.text('Send as Image (PNG)'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();

    expect(find.byKey(const Key('export_preview_sheet')), findsOneWidget);
    expect(find.byKey(const Key('export_header_title_field')), findsOneWidget);
    expect(find.byKey(const Key('export_include_date_chip')), findsOneWidget);
    expect(find.byKey(const Key('export_preview_share_btn')), findsOneWidget);
    expect(find.byKey(const Key('export_preview_whatsapp_btn')), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('Indian number format, toolbar Undo/Redo, Total long-press copy, and Result Copy',
      (WidgetTester tester) async {
    expect(
      CalcEngine.formatNumber(
        1234567.89,
        const AppSettings(
          resultDisplayFormat: ResultDisplayFormat.indianCommaDot,
          displayCurrencyCode: 'INR',
        ),
      ),
      '₹12,34,567.89',
    );
    expect(
      CalcEngine.formatNumber(
        100000,
        const AppSettings(
          resultDisplayFormat: ResultDisplayFormat.indianCommaDot,
          displayCurrencyCode: '',
        ),
      ),
      '1,00,000',
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '100');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('+')));
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('5')));
    await tester.tap(find.descendant(of: find.byType(KeypadPanel), matching: find.text('0')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹150'), findsOneWidget);

    // Undo reverts last edit cleanly; Redo restores it
    await tester.tap(find.byKey(const Key('toolbar_undo_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toolbar_undo_btn')));
    await tester.tap(find.byKey(const Key('toolbar_undo_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹150'), findsNothing);

    await tester.tap(find.byKey(const Key('toolbar_redo_btn')));
    await tester.tap(find.byKey(const Key('toolbar_redo_btn')));
    await tester.tap(find.byKey(const Key('toolbar_redo_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹150'), findsOneWidget);

    // Long-press Total pill copies total with confirmation SnackBar
    await tester.longPress(find.byKey(const Key('toolbar_total_pill')));
    await tester.pumpAndSettle();
    expect(find.text('Copied Total: ₹150'), findsOneWidget);

    // Tap Total pill opens ResultDetailDialog with Copy Total button
    await tester.tap(find.byKey(const Key('toolbar_total_pill')));
    await tester.pumpAndSettle();
    expect(find.text('Copy Total'), findsOneWidget);
  });

  testWidgets('Top currency symbol defaults to Rupee and changes symbol + number format across currencies',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final chip = find.byKey(const Key('appbar_currency_chip'));
    expect(chip, findsOneWidget);
    expect(find.descendant(of: chip, matching: find.text('₹')), findsOneWidget);
    expect(find.text('Smart Calc'), findsOneWidget);

    // Default INR displays Indian number grouping with ₹ prefix
    await tester.enterText(find.byType(TextField).first, '1234567.89');
    await tester.pumpAndSettle();
    expect(find.text('₹12,34,567.89'), findsOneWidget);
    expect(find.text('Total: ₹12,34,567.89'), findsOneWidget);

    // Open currency selector -> pick USD -> switches to $ + Western grouping
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('currency_picker_sheet')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('currency_search_field')), 'USD');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('currency_option_USD')));
    await tester.pumpAndSettle();

    expect(find.descendant(of: chip, matching: find.text('\$')), findsOneWidget);
    expect(find.text('\$1,234,567.89'), findsOneWidget);
    expect(find.text('Total: \$1,234,567.89'), findsOneWidget);

    // Switch to EUR -> switches to € + European dot-comma grouping
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('currency_search_field')), 'EUR');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('currency_option_EUR')));
    await tester.pumpAndSettle();

    expect(find.descendant(of: chip, matching: find.text('€')), findsOneWidget);
    expect(find.text('€1.234.567,89'), findsOneWidget);
    expect(find.text('Total: €1.234.567,89'), findsOneWidget);
  });

  testWidgets('Saved Files supports search, pin to top, Total previews, and voice language chip',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const voiceChannel = MethodChannel('com.krish.calc/voice');
    String? requestedLocale;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, (MethodCall call) async {
      if (call.method == 'startVoiceTyping') {
        final args = (call.arguments as Map?) ?? {};
        requestedLocale = args['localeId'] as String?;
        return {'started': true, 'mode': 'inline'};
      }
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(voiceChannel, null);
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // Test in-banner voice language chip while listening
    await tester.tap(find.byKey(const Key('voice_typing_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voice_lang_chip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice_lang_chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hindi (हिन्दी)'));
    await tester.pumpAndSettle();
    expect(requestedLocale, 'hi-IN');
    expect(find.text('HI'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Save two notes -> verify Total previews, Pin-to-top sorting, and Search
    Future<void> saveNote(String title, String body) async {
      await tester.tap(find.byTooltip('New File'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, body);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save / Files'));
      await tester.pumpAndSettle();
      final dlgField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(dlgField, title);
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
    }

    await saveNote('Groceries', '100 + 50');
    await saveNote('Rent', '5000');

    await tester.tap(find.byTooltip('New File'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BROWSE FILES'));
    await tester.pumpAndSettle();

    expect(find.text('Total: ₹150'), findsOneWidget);
    expect(find.text('Total: ₹5,000'), findsOneWidget);
    // Before pinning, newer 'Rent' is above older 'Groceries'.
    expect(
      tester.getTopLeft(find.text('Rent')).dy,
      lessThan(tester.getTopLeft(find.text('Groceries')).dy),
    );

    // Pin 'Groceries' -> moves above 'Rent'.
    final groceriesTile = find.ancestor(
      of: find.text('Groceries'),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(
      of: groceriesTile,
      matching: find.byIcon(Icons.push_pin_outlined),
    ));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Groceries')).dy,
      lessThan(tester.getTopLeft(find.text('Rent')).dy),
    );

    // Search filters saved files cleanly
    await tester.enterText(find.byKey(const Key('files_search_field')), 'Grocer');
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Rent'), findsNothing);
  });

  testWidgets('QA regressions: single-tap total dialog width, mobile save row, 1 version, floating switch & double newline',
      (WidgetTester tester) async {
    // 1. Desktop wide layout (1280x800): Total dialog <= 420px wide on first tap + blank line retained
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final editorFinder = find.byType(TextField).first;
    await tester.tap(editorFinder);
    await tester.enterText(editorFinder, '100 + 200\n\n50 * 2');
    await tester.pumpAndSettle();

    expect(find.text('Total: ₹400'), findsOneWidget);

    // Single tap on toolbar_total_pill opens ResultDetailDialog without Tooltip blocking
    await tester.tap(find.byKey(const Key('toolbar_total_pill')));
    await tester.pumpAndSettle();
    expect(find.byType(ResultDetailDialog), findsOneWidget);
    final dlgRect = tester.getRect(find.descendant(
      of: find.byType(ResultDetailDialog),
      matching: find.byType(ConstrainedBox),
    ).first);
    expect(dlgRect.width, lessThanOrEqualTo(420.1));

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 2. Narrow phone layout (390x844): Save dialog actions sit on one horizontal row & Files shows '1 version'
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('appbar_save_button')));
    await tester.pumpAndSettle();

    final browseY = tester.getCenter(find.text('BROWSE FILES')).dy;
    final cancelY = tester.getCenter(find.text('CANCEL')).dy;
    final saveY = tester.getCenter(find.text('SAVE')).dy;
    expect((browseY - cancelY).abs(), lessThan(4.0));
    expect((cancelY - saveY).abs(), lessThan(4.0));

    final dlgField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dlgField, 'Desktop Check');
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('appbar_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BROWSE FILES'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 version'), findsOneWidget);
    expect(find.textContaining('1 versions'), findsNothing);
    expect(find.text('Trash / Recover'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 3. Settings -> Floating widget rebuilds live when toggled & opens in-app card via button
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Floating widget'));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await tester.tap(find.byKey(const Key('open_floating_widget_now_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android phone moves Undo/Redo cleanly to top bar and keeps keypad row large and visible',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    final undoFinder = find.byKey(const Key('toolbar_undo_btn'));
    final redoFinder = find.byKey(const Key('toolbar_redo_btn'));

    // Undo/Redo are in the top AppBar, not inside the bottom KeypadPanel strip
    expect(
      find.descendant(of: find.byType(AppBar), matching: undoFinder),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(AppBar), matching: redoFinder),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(KeypadPanel), matching: undoFinder),
      findsNothing,
    );
    expect(
      find.descendant(of: find.byType(KeypadPanel), matching: redoFinder),
      findsNothing,
    );

    final undoRect = tester.getRect(undoFinder);
    final redoRect = tester.getRect(redoFinder);
    expect(undoRect.bottom, lessThan(110.0));
    expect(redoRect.bottom, lessThan(110.0));
    expect(undoRect.height, greaterThanOrEqualTo(28.0));
    expect(undoRect.width, greaterThanOrEqualTo(55.0));
    expect(redoRect.height, greaterThanOrEqualTo(28.0));
    expect(redoRect.width, greaterThanOrEqualTo(55.0));

    // Remaining bottom keypad row buttons stay large & uncrushed even on 360dp width
    for (final key in const [
      Key('voice_typing_button'),
      Key('voice_record_button'),
      Key('bold_text_toggle_btn'),
    ]) {
      final rect = tester.getRect(find.byKey(key));
      expect(rect.height, greaterThanOrEqualTo(28.0));
      expect(rect.width, greaterThanOrEqualTo(28.0));
    }

    // Also verify Undo/Redo sit in the top AppBar on wide desktop/tablet layout
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AppBar), matching: undoFinder),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byType(AppBar), matching: redoFinder),
      findsOneWidget,
    );
  });

  testWidgets('Redesigned left drawer and direct Share to WhatsApp defaults to PNG image',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const platformChannel = MethodChannel('com.krish.calc/platform');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final sharedImages = <Map<dynamic, dynamic>>[];
    final sharedTexts = <Map<dynamic, dynamic>>[];
    messenger.setMockMethodCallHandler(platformChannel, (MethodCall call) async {
      if (call.method == 'shareAttachmentToWhatsApp') {
        sharedImages.add((call.arguments as Map).cast<dynamic, dynamic>());
        return 'whatsapp';
      }
      if (call.method == 'shareToWhatsApp') {
        sharedTexts.add((call.arguments as Map).cast<dynamic, dynamic>());
        return 'whatsapp';
      }
      if (call.method == 'playClickSound') return true;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platformChannel, null));

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Rice 500\nOil 250');
    await tester.pumpAndSettle();

    // Open left 3-bar drawer -> verify updated section cards & Google Drive shortcut
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('main_navigation_drawer')), findsOneWidget);
    expect(find.text('QUICK ACTIONS'), findsOneWidget);
    expect(find.text('LIBRARY & BACKUP'), findsOneWidget);
    expect(find.text('TOOLS & SETTINGS'), findsOneWidget);
    expect(find.text('Google Drive Backup'), findsOneWidget);
    expect(find.text('IMAGE'), findsOneWidget);

    // Tap Share to WhatsApp -> defaults directly to PNG image (not plain text)
    await tester.ensureVisible(find.text('Share to WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share to WhatsApp'));
    await tester.pump();
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (sharedImages.isEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();

    expect(sharedTexts, isEmpty);
    expect(sharedImages.length, 1);
    expect(sharedImages.first['mimeType'], 'image/png');
    expect(sharedImages.first['filename'].toString(), endsWith('.png'));
    expect((sharedImages.first['bytes'] as Uint8List), isNotEmpty);

    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Online Help displays contact mobile number +91 9700836368 at top',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Online Help'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('main_navigation_drawer')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('Online Help'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Online Help'));
    await tester.pumpAndSettle();

    final contactCard = find.byKey(const Key('help_contact_card'));
    expect(contactCard, findsOneWidget);
    expect(find.text('+91 9700836368'), findsOneWidget);

    final firstHelpSection = find.text('Basic Calculations & Mixed Text');
    expect(firstHelpSection, findsOneWidget);
    expect(
      tester.getTopLeft(contactCard).dy <
          tester.getTopLeft(firstHelpSection).dy,
      isTrue,
    );

    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Copied support number +91 9700836368'), findsOneWidget);
  });

  testWidgets(
      'How to Use App, Templates, Clear Sheet with Undo, Folder Total, Duplicate & WhatsApp format preference',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const platformChannel = MethodChannel('com.krish.calc/platform');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final sentAttachments = <Map<dynamic, dynamic>>[];
    messenger.setMockMethodCallHandler(platformChannel, (MethodCall call) async {
      if (call.method == 'shareAttachmentToWhatsApp') {
        sentAttachments.add((call.arguments as Map).cast<dynamic, dynamic>());
        return 'whatsapp';
      }
      if (call.method == 'playClickSound') return true;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platformChannel, null));

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KrishCalcApp());
    await tester.pumpAndSettle();

    // 1. Open Left Drawer -> How to Use App -> shows all features + support +91 9700836368 + sample loader
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('How to Use App'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('main_navigation_drawer')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('How to Use App'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to Use App'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('how_to_use_contact_card')), findsOneWidget);
    expect(find.text('+91 9700836368'), findsOneWidget);
    expect(find.text('Type Notes & Numbers Together (Live Total)'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('how_to_use_try_sample_btn')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('how_to_use_try_sample_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹1,031'), findsOneWidget);

    // 2. Templates sheet from Left Drawer loads Shop Bill with 18% GST cleanly
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('templates_picker_sheet')), findsOneWidget);
    await tester.tap(find.text('Shop Bill with 18% GST'));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹2,006'), findsOneWidget);

    // 3. Clear Sheet with confirmation & Undo restore
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Clear Sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear Sheet'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('clear_sheet_confirm_dialog')), findsOneWidget);
    await tester.tap(find.text('CLEAR'));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toolbar_undo_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Total: ₹2,006'), findsOneWidget);

    // 4. Save file -> verify Combined Folder Total & Duplicate in Saved Files
    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'GST Bill 1',
    );
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Save / Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BROWSE FILES'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('files_folder_total_banner')), findsOneWidget);
    expect(find.textContaining('₹2,006'), findsWidgets);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text('GST Bill 1 (Copy)'), findsOneWidget);
    expect(find.textContaining('₹4,012'), findsOneWidget);

    // 5. Switch Default WhatsApp Share to PDF in Editor Settings & verify PDF sent directly
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editor Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_whatsapp_default_tile')),
      180,
    );
    await tester.tap(find.byKey(const Key('settings_whatsapp_default_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF Document'));
    await tester.pumpAndSettle();
    expect(find.text('PDF Document'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Share to WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.text('PDF'), findsOneWidget);
    await tester.tap(find.text('Share to WhatsApp'));
    await tester.pump();
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (sentAttachments.isEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();

    expect(sentAttachments.length, 1);
    expect(sentAttachments.first['mimeType'], 'application/pdf');
    expect(sentAttachments.first['filename'].toString(), endsWith('.pdf'));

    debugDefaultTargetPlatformOverride = null;
  });
}
