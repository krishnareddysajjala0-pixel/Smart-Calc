import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../engine/currency_converter.dart';
import '../../models/app_settings.dart';
import '../../models/theme_presets.dart';
import '../../services/floating_service.dart';
import '../../services/sound_haptic_service.dart';
import '../../services/voice_service.dart';
import '../../state/app_controller.dart';
import '../widgets/color_picker_dialog.dart';
import '../widgets/currency_picker_sheet.dart';
import 'customize_keypad_list_screen.dart';
import 'google_drive_backup_screen.dart';
import 'passcode_screen.dart';
import 'user_extensions_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFFFF9500),
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final theme = settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Settings'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            _sectionHeader('Application Settings'),
          ListTile(
            leading: const Icon(Icons.phone_android),
            title: const Text('UI Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _UiSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.calculate_outlined),
            title: const Text('Calculation Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _CalculationSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: const Text('Editor Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _EditorSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.keyboard),
            title: const Text('Keypad Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _KeypadSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _AppearanceSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.extension),
            title: const Text('User extensions'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    UserExtensionsScreen(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.picture_in_picture_alt),
            title: const Text('Floating widget'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _FloatingWidgetSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Passcode Security'),
            subtitle:
                Text(settings.passcodeEnabled ? 'Enabled' : 'Disabled'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _SecuritySettingsPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: const Text('File Settings'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _FileSettingsPage(controller: widget.controller),
              ),
            ),
          ),
          const Divider(),
          _sectionHeader('Backup/Restore Settings'),
          AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) {
              final connected = widget.controller.isDriveConnected;
              final email = widget.controller.driveMapping.accountEmail ?? '';
              final autoOn = widget.controller.settings.googleDriveAutoBackup;
              return ListTile(
                key: const Key('settings_google_drive_tile'),
                leading: Icon(
                  connected
                      ? Icons.cloud_done_outlined
                      : Icons.add_to_drive_rounded,
                  color: connected ? const Color(0xFF1E8E3E) : null,
                ),
                title: const Text('Google Drive Backup & Restore'),
                subtitle: Text(
                  connected
                      ? '$email • Auto-backup ${autoOn ? 'ON' : 'OFF'}'
                      : 'Mirrored folders, auto-backup & reinstall restore',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => GoogleDriveBackupScreen(
                      controller: widget.controller,
                    ),
                  ),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: const Text('Import/Export Settings'),
            onTap: () => _showJsonPortDialog(isFilesBackup: false),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('File backup/restore'),
            onTap: () => _showJsonPortDialog(isFilesBackup: true),
          ),
          const Divider(),
          _sectionHeader('Others'),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy Policy'),
            subtitle: const Text('View data practices & online policy link'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    _PrivacyPolicyPage(controller: widget.controller),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Share Smart Calc with friends'),
            onTap: () {
              SharePlus.instance.share(
                ShareParams(
                  text:
                      'Check out Smart Calc — the real-time notepad math calculator with variables, unit & currency conversions, custom keypads, and JS functions!',
                ),
              );
            },
          ),
          const SizedBox(height: 36),
        ],
      ),
      ),
    );
  }

  Future<void> _showJsonPortDialog({required bool isFilesBackup}) async {
    final jsonStr = isFilesBackup
        ? widget.controller.exportFilesBackupJson()
        : widget.controller.exportSettingsJson();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            isFilesBackup ? 'File backup/restore' : 'Import/Export Settings'),
        content: Text(
          isFilesBackup
              ? 'Export all saved files, folders & version history as JSON, or restore from a backup.'
              : 'Export all settings, themes, custom keypads & user extensions, or import from JSON.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonStr));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('JSON copied to clipboard')),
              );
            },
            child: const Text('COPY JSON'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              SharePlus.instance.share(
                ShareParams(
                  text: jsonStr,
                  subject: isFilesBackup
                      ? 'smart_calc_backup.json'
                      : 'smart_calc_settings.json',
                ),
              );
            },
            child: const Text('SHARE'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _importFromFileOrPaste(isFilesBackup: isFilesBackup);
            },
            child: const Text('IMPORT / RESTORE'),
          ),
        ],
      ),
    );
  }

  Future<void> _importFromFileOrPaste({required bool isFilesBackup}) async {
    final pasteCtrl = TextEditingController();
    String? pasteError;
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isFilesBackup ? 'Restore Backup' : 'Import Settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_file),
                label: const Text('Pick JSON File'),
                onPressed: () async {
                  final files = await FilePicker.pickFiles(
                    type: FileType.custom,
                    allowedExtensions: ['json', 'txt'],
                  );
                  if (files.isNotEmpty) {
                    final f = files.first;
                    final bytes = await f.readAsBytes();
                    final content = utf8.decode(bytes);
                    if (content.trim().isEmpty) {
                      setDlg(() => pasteError = 'Selected file is empty');
                      return;
                    }
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop(content);
                    }
                  }
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pasteCtrl,
                maxLines: 5,
                onChanged: (_) {
                  if (pasteError != null) setDlg(() => pasteError = null);
                },
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: 'Or paste exported JSON here...',
                  errorText: pasteError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
                onPressed: () {
                  final trimmed = pasteCtrl.text.trim();
                  if (trimmed.isEmpty) {
                    setDlg(() => pasteError =
                        'Please paste JSON data or pick a file');
                    return;
                  }
                  Navigator.of(ctx).pop(trimmed);
                },
                child: const Text('APPLY')),
          ],
        ),
      ),
    );

    if (raw != null && raw.isNotEmpty) {
      final ok = isFilesBackup
          ? await widget.controller.importFilesBackupJson(raw)
          : await widget.controller.importSettingsJson(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok ? 'Import successful!' : 'Invalid JSON data'),
          ),
        );
      }
    }
  }
}

// ---------------- UI Settings ----------------
class _UiSettingsPage extends StatelessWidget {
  final AppController controller;
  const _UiSettingsPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final theme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('UI Settings'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('No screen timeout'),
            subtitle: const Text('Keep the screen turned on'),
            value: s.noScreenTimeout,
            onChanged: (v) =>
                controller.updateSettings(s.copyWith(noScreenTimeout: v)),
          ),
          SwitchListTile(
            title: const Text('Show action bar'),
            subtitle: const Text('Swipe from left edge to open menu if hidden'),
            value: s.showActionBar,
            onChanged: (v) =>
                controller.updateSettings(s.copyWith(showActionBar: v)),
          ),
          SwitchListTile(
            title: const Text('Full screen mode'),
            subtitle: const Text('Hide system status bar'),
            value: s.fullScreenMode,
            onChanged: (v) {
              controller.updateSettings(s.copyWith(fullScreenMode: v));
              SystemChrome.setEnabledSystemUIMode(
                v ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
              );
            },
          ),
          ListTile(
            title: const Text('Keypad Layout Mode'),
            subtitle: Text(s.tabletLayoutMode.name),
            onTap: () async {
              final chosen = await _pickOption<TabletLayoutMode>(
                context,
                'Keypad Layout Mode',
                [
                  const _Opt(TabletLayoutMode.auto, 'Auto (Tablet >= 600dp)'),
                  const _Opt(TabletLayoutMode.phone, 'Phone (5x4)'),
                  const _Opt(TabletLayoutMode.tablet, 'Tablet (10x4)'),
                ],
                s.tabletLayoutMode,
              );
              if (chosen != null) {
                controller.updateSettings(s.copyWith(tabletLayoutMode: chosen));
              }
            },
          ),
        ],
      ),
    );
  }
}

// ---------------- Calculation Settings ----------------
class _CalculationSettingsPage extends StatefulWidget {
  final AppController controller;
  const _CalculationSettingsPage({required this.controller});

  @override
  State<_CalculationSettingsPage> createState() =>
      _CalculationSettingsPageState();
}

class _CalculationSettingsPageState extends State<_CalculationSettingsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.settings;
    final theme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    String roundingLabel(RoundingBehavior r) => switch (r) {
          RoundingBehavior.halfUp => 'Rounding off',
          RoundingBehavior.roundUp => 'Round up',
          RoundingBehavior.roundDown => 'Round down',
          RoundingBehavior.halfEven => 'Bankers rounding',
        };

    String fmtLabel(ResultDisplayFormat f) => switch (f) {
          ResultDisplayFormat.commaDot => '1,234,567.89',
          ResultDisplayFormat.thinSpaceDot => '1\u2009234\u2009567.89',
          ResultDisplayFormat.plainDot => '1234567.89',
          ResultDisplayFormat.dotComma => '1.234.567,89',
          ResultDisplayFormat.spaceComma => '1 234 567,89',
          ResultDisplayFormat.indianCommaDot => '12,34,567.89 (Indian)',
        };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Calculation Settings'),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.memory),
            title: const Text('Calculation accuracy'),
            subtitle: Text(s.highPrecision ? 'High-Precision' : 'Standard'),
            onTap: () async {
              final v = await _pickOption<bool>(
                context,
                'Calculation accuracy',
                const [
                  _Opt(false, 'Standard (Fast)'),
                  _Opt(true, 'High-Precision (Decimal)'),
                ],
                s.highPrecision,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(highPrecision: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.architecture),
            title: const Text('Angle setting'),
            subtitle: Text(switch (s.angleUnit) {
              AngleUnit.degrees => 'Degree',
              AngleUnit.radians => 'Radian',
              AngleUnit.gradians => 'Gradian',
            }),
            onTap: () async {
              final v = await _pickOption<AngleUnit>(
                context,
                'Angle setting',
                const [
                  _Opt(AngleUnit.radians, 'Radian'),
                  _Opt(AngleUnit.degrees, 'Degree'),
                  _Opt(AngleUnit.gradians, 'Gradian'),
                ],
                s.angleUnit,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(angleUnit: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.exposure_zero),
            title: const Text('Number of decimal places'),
            subtitle: Text('${s.decimalPlaces}'),
            onTap: () async {
              final v = await _pickOption<int>(
                context,
                'Number of decimal places',
                [for (int i = 0; i <= 15; i++) _Opt(i, '$i')],
                s.decimalPlaces,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(decimalPlaces: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.rounded_corner),
            title: const Text('Rounding behavior'),
            subtitle: Text(roundingLabel(s.roundingBehavior)),
            onTap: () async {
              final v = await _pickOption<RoundingBehavior>(
                context,
                'Rounding behavior',
                const [
                  _Opt(RoundingBehavior.halfUp, 'Rounding off (Half Up)'),
                  _Opt(RoundingBehavior.roundUp, 'Round up'),
                  _Opt(RoundingBehavior.roundDown, 'Round down'),
                  _Opt(RoundingBehavior.halfEven, 'Bankers rounding'),
                ],
                s.roundingBehavior,
              );
              if (v != null) {
                widget.controller
                    .updateSettings(s.copyWith(roundingBehavior: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.currency_rupee_rounded),
            title: const Text('Currency symbol & auto format'),
            subtitle: Text(() {
              final code = s.displayCurrencyCode.trim().toUpperCase();
              if (code.isEmpty || code == 'NONE') {
                return 'Plain Numbers (No currency symbol)';
              }
              final info = CurrencyConverterEngine.findByCode(code);
              final sym = CurrencyConverterEngine.symbolForCode(code);
              return info != null
                  ? (kIsWeb
                      ? '${info.code} — ${info.description} ($sym)'
                      : '${info.flag} ${info.code} — ${info.description} ($sym)')
                  : '$code ($sym)';
            }()),
            onTap: () =>
                showCurrencyFormatPickerSheet(context, widget.controller),
          ),
          ListTile(
            leading: const Icon(Icons.tag),
            title: const Text('Results display format'),
            subtitle: Text(fmtLabel(s.resultDisplayFormat)),
            onTap: () async {
              final v = await _pickOption<ResultDisplayFormat>(
                context,
                'Results display format',
                const [
                  _Opt(ResultDisplayFormat.commaDot, '1,234,567.89'),
                  _Opt(ResultDisplayFormat.thinSpaceDot,
                      '1\u2009234\u2009567.89 (Thin space)'),
                  _Opt(ResultDisplayFormat.plainDot, '1234567.89'),
                  _Opt(ResultDisplayFormat.dotComma, '1.234.567,89'),
                  _Opt(ResultDisplayFormat.spaceComma, '1 234 567,89'),
                  _Opt(ResultDisplayFormat.indianCommaDot,
                      '12,34,567.89 (Indian Lakhs/Crores)'),
                ],
                s.resultDisplayFormat,
              );
              if (v != null) {
                widget.controller
                    .updateSettings(s.copyWith(resultDisplayFormat: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.calendar_today),
            title: const Text('Date format'),
            subtitle: Text(s.dateFormat),
            onTap: () async {
              final v = await _pickOption<String>(
                context,
                'Date format',
                const [
                  _Opt('yyyy/MM/dd', 'yyyy/MM/dd'),
                  _Opt('dd/MM/yyyy', 'dd/MM/yyyy'),
                  _Opt('MM/dd/yyyy', 'MM/dd/yyyy'),
                  _Opt('yyyy-MM-dd', 'yyyy-MM-dd'),
                ],
                s.dateFormat,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(dateFormat: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.format_align_left),
            title: const Text('Results display position'),
            subtitle: Text(s.resultAlignment == ResultAlignment.left
                ? 'Left alignment'
                : 'Right alignment'),
            onTap: () async {
              final v = await _pickOption<ResultAlignment>(
                context,
                'Results display position',
                const [
                  _Opt(ResultAlignment.left, 'Left alignment'),
                  _Opt(ResultAlignment.right, 'Right alignment'),
                ],
                s.resultAlignment,
              );
              if (v != null) {
                widget.controller
                    .updateSettings(s.copyWith(resultAlignment: v));
              }
            },
          ),
          CheckboxListTile(
            secondary: const Icon(Icons.pin),
            title: const Text('Fix number of decimal places'),
            value: s.fixDecimalPlaces,
            onChanged: (v) => widget.controller
                .updateSettings(s.copyWith(fixDecimalPlaces: v ?? false)),
          ),
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('Customize the results dialog'),
            onTap: () => _customizeResultsDialog(s),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.percent),
            title: const Text('Tax Rate (%)'),
            subtitle: Text('${s.taxRate}%'),
            onTap: () async {
              final v = await _promptString(
                  context, 'Tax Rate (%)', '${s.taxRate}');
              if (v == null) return;
              final d = double.tryParse(v.trim());
              if (d == null) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                            Text('Please enter a valid number for Tax Rate')),
                  );
                }
                return;
              }
              widget.controller.updateSettings(s.copyWith(taxRate: d));
            },
          ),
          ListTile(
            leading: const Icon(Icons.attach_money),
            title: const Text('Symbol to refer to a previous answer'),
            subtitle: Text(s.lineRefSymbol),
            onTap: () async {
              final v = await _pickOption<String>(
                context,
                'Line reference symbol',
                const [_Opt('\$', '\$'), _Opt('#', '#')],
                s.lineRefSymbol,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(lineRefSymbol: v));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.functions),
            title: const Text('Keyword to calculate subtotal'),
            subtitle: Text(s.subtotalKeyword),
            onTap: () async {
              final v = await _promptString(
                  context, 'Subtotal keyword', s.subtotalKeyword);
              if (v == null) return;
              if (v.trim().isEmpty) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Subtotal keyword cannot be empty')),
                  );
                }
                return;
              }
              widget.controller
                  .updateSettings(s.copyWith(subtotalKeyword: v.trim()));
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.currency_exchange),
            title: const Text('Use currency converter'),
            value: s.useCurrencyConverter,
            onChanged: (v) => widget.controller
                .updateSettings(s.copyWith(useCurrencyConverter: v)),
          ),
        ],
      ),
    );
  }

  Future<void> _customizeResultsDialog(AppSettings s) async {
    var cfg = s.resultDialogConfig;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Customize the results dialog'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CheckboxListTile(
                title: const Text('Decimal'),
                value: cfg.showDecimal,
                onChanged: (v) =>
                    setDlg(() => cfg = cfg.copyWith(showDecimal: v)),
              ),
              CheckboxListTile(
                title: const Text('Hex'),
                value: cfg.showHex,
                onChanged: (v) => setDlg(() => cfg = cfg.copyWith(showHex: v)),
              ),
              CheckboxListTile(
                title: const Text('Binary'),
                value: cfg.showBinary,
                onChanged: (v) =>
                    setDlg(() => cfg = cfg.copyWith(showBinary: v)),
              ),
              CheckboxListTile(
                title: const Text('Octal'),
                value: cfg.showOctal,
                onChanged: (v) =>
                    setDlg(() => cfg = cfg.copyWith(showOctal: v)),
              ),
              CheckboxListTile(
                title: const Text('Tax included'),
                value: cfg.showTaxIncluded,
                onChanged: (v) =>
                    setDlg(() => cfg = cfg.copyWith(showTaxIncluded: v)),
              ),
              CheckboxListTile(
                title: const Text('Tax excluded'),
                value: cfg.showTaxExcluded,
                onChanged: (v) =>
                    setDlg(() => cfg = cfg.copyWith(showTaxExcluded: v)),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
              onPressed: () {
                widget.controller
                    .updateSettings(s.copyWith(resultDialogConfig: cfg));
                Navigator.of(ctx).pop();
              },
              child: const Text('SAVE'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- Editor Settings ----------------
class _EditorSettingsPage extends StatelessWidget {
  final AppController controller;
  const _EditorSettingsPage({required this.controller});

  static String _whatsAppPrefLabel(WhatsAppSharePreference pref) {
    switch (pref) {
      case WhatsAppSharePreference.image:
        return 'Image (PNG) — Default';
      case WhatsAppSharePreference.pdf:
        return 'PDF Document';
      case WhatsAppSharePreference.ask:
        return 'Ask Every Time (Image / PDF / Text)';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.settings;
        final theme = s.activeTheme(
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Color(theme.actionBarBg),
            foregroundColor: Color(theme.actionBarText),
            title: const Text('Editor Settings'),
          ),
          body: ListView(
            children: [
              ListTile(
                title: const Text('Font'),
                subtitle: Text(s.fontFamily),
                onTap: () async {
                  final v = await _pickOption<String>(
                    context,
                    'Font',
                    const [
                      _Opt('Sans', 'Sans (Default)'),
                      _Opt('Monospace', 'Monospace'),
                      _Opt('Serif', 'Serif'),
                    ],
                    s.fontFamily,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(fontFamily: v));
                  }
                },
              ),
              ListTile(
                title: const Text('Text size (Editor & Results)'),
                subtitle: Text('${s.textSize.round()} sp'),
                onTap: () async {
                  final v = await _pickOption<double>(
                    context,
                    'Text size',
                    [
                      for (final sz in [12.0, 14.0, 16.0, 18.0, 20.0, 22.0, 24.0])
                        _Opt(sz, '${sz.round()} sp')
                    ],
                    s.textSize,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(
                      textSize: v,
                      resultTextSize: v,
                      lineNoTextSize: (v - 1).clamp(11.0, 24.0),
                      totalTextSize: v,
                    ));
                  }
                },
              ),
              SwitchListTile(
                title: const Text('Bold text while typing'),
                subtitle: const Text(
                    'Display typed expressions, notes & results in bold'),
                value: s.boldEditorText,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(boldEditorText: v)),
              ),
              SwitchListTile(
                title: const Text('Show line numbers'),
                value: s.showLineNumbers,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(showLineNumbers: v)),
              ),
              SwitchListTile(
                title: const Text('Show ruled line'),
                value: s.showRuledLine,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(showRuledLine: v)),
              ),
              SwitchListTile(
                title: const Text('Caret Row Highlighting'),
                value: s.caretRowHighlighting,
                onChanged: (v) => controller
                    .updateSettings(s.copyWith(caretRowHighlighting: v)),
              ),
              SwitchListTile(
                title: const Text('Insert Smart Spaces'),
                value: s.insertSmartSpaces,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(insertSmartSpaces: v)),
              ),
              ListTile(
                title: const Text('Voice typing language'),
                subtitle: Text(
                  VoiceLocaleOption.byLocaleId(s.voiceLocaleId).label,
                ),
                onTap: () async {
                  final v = await _pickOption<String>(
                    context,
                    'Voice typing language',
                    [
                      for (final opt in VoiceLocaleOption.curated)
                        _Opt(opt.localeId, '${opt.label} (${opt.shortCode})')
                    ],
                    s.voiceLocaleId,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(voiceLocaleId: v));
                  }
                },
              ),
              ListTile(
                key: const Key('settings_whatsapp_default_tile'),
                title: const Text('Default WhatsApp share'),
                subtitle: Text(_whatsAppPrefLabel(s.whatsAppSharePreference)),
                onTap: () async {
                  final v = await _pickOption<WhatsAppSharePreference>(
                    context,
                    'Default WhatsApp Share Format',
                    const [
                      _Opt(
                        WhatsAppSharePreference.image,
                        'Image (PNG) — Default',
                      ),
                      _Opt(
                        WhatsAppSharePreference.pdf,
                        'PDF Document',
                      ),
                      _Opt(
                        WhatsAppSharePreference.ask,
                        'Ask Every Time (Image / PDF / Text)',
                      ),
                    ],
                    s.whatsAppSharePreference,
                  );
                  if (v != null) {
                    controller.updateSettings(
                      s.copyWith(whatsAppSharePreference: v),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------- Keypad Settings ----------------
class _KeypadSettingsPage extends StatelessWidget {
  final AppController controller;
  const _KeypadSettingsPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.settings;
        final theme = s.activeTheme(
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Color(theme.actionBarBg),
            foregroundColor: Color(theme.actionBarText),
            title: const Text('Keypad Settings'),
          ),
          body: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Customize Keypad'),
                subtitle: const Text('Order, enable/disable, or edit keypads'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CustomizeKeypadListScreen(controller: controller),
                  ),
                ),
              ),
              ListTile(
                title: const Text('Key arrangement'),
                subtitle: Text(s.keyArrangement == KeyArrangement.calculator
                    ? 'Calculator (7 8 9 top)'
                    : 'Phone (1 2 3 top)'),
                onTap: () async {
                  final v = await _pickOption<KeyArrangement>(
                    context,
                    'Key arrangement',
                    const [
                      _Opt(KeyArrangement.calculator, 'Calculator (7 8 9 top)'),
                      _Opt(KeyArrangement.phone, 'Phone (1 2 3 top)'),
                    ],
                    s.keyArrangement,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(keyArrangement: v));
                  }
                },
              ),
              ListTile(
                title: const Text('Button text size'),
                subtitle: Text(s.buttonTextSize.name),
                onTap: () async {
                  final v = await _pickOption<KeypadButtonSize>(
                    context,
                    'Button text size',
                    const [
                      _Opt(KeypadButtonSize.small, 'Small'),
                      _Opt(KeypadButtonSize.medium, 'Medium'),
                      _Opt(KeypadButtonSize.large, 'Large'),
                    ],
                    s.buttonTextSize,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(buttonTextSize: v));
                  }
                },
              ),
              if (!kIsWeb)
                SwitchListTile(
                  title: const Text('Vibrate on touch'),
                  value: s.vibrateOnTouch,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(vibrateOnTouch: v)),
                ),
              SwitchListTile(
                title: const Text('Play sound on touch'),
                value: s.playSoundOnTouch,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(playSoundOnTouch: v)),
              ),
              ListTile(
                title: const Text('Sub button caption'),
                subtitle: Text(s.subButtonCaption == SubButtonCaption.operations
                    ? 'Show operations'
                    : 'Ellipsis mark (...)'),
                onTap: () async {
                  final v = await _pickOption<SubButtonCaption>(
                    context,
                    'Sub button caption',
                    const [
                      _Opt(SubButtonCaption.ellipsis, 'Ellipsis mark (...)'),
                      _Opt(SubButtonCaption.operations, 'The operations'),
                    ],
                    s.subButtonCaption,
                  );
                  if (v != null) {
                    controller.updateSettings(s.copyWith(subButtonCaption: v));
                  }
                },
              ),
              ListTile(
                title: const Text('Sub button input method'),
                subtitle: Text(
                    s.subButtonInputMethod == SubButtonInputMethod.longTap
                        ? 'Long Tap'
                        : 'Swipe Up/Down'),
                onTap: () async {
                  final v = await _pickOption<SubButtonInputMethod>(
                    context,
                    'Sub button input method',
                    const [
                      _Opt(SubButtonInputMethod.longTap, 'Long Tap'),
                      _Opt(SubButtonInputMethod.swipe, 'Swipe'),
                    ],
                    s.subButtonInputMethod,
                  );
                  if (v != null) {
                    controller.updateSettings(
                        s.copyWith(subButtonInputMethod: v));
                  }
                },
              ),
              SwitchListTile(
                title: const Text('Use the popup keypad'),
                subtitle:
                    const Text('Show parameter helper popup for functions'),
                value: s.usePopupKeypad,
                onChanged: (v) =>
                    controller.updateSettings(s.copyWith(usePopupKeypad: v)),
              ),
              if (!kIsWeb)
                SwitchListTile(
                  title: const Text('Fit the height to soft keyboard'),
                  value: s.fitHeightToSoftKeyboard,
                  onChanged: (v) => controller
                      .updateSettings(s.copyWith(fitHeightToSoftKeyboard: v)),
                ),
              if (kIsWeb || !s.fitHeightToSoftKeyboard)
                ListTile(
                  title: const Text('Percentage of height to the screen (%)'),
                  subtitle: Slider(
                    value: s.keypadHeightPercent,
                    min: 28,
                    max: 60,
                    divisions: 16,
                    label: '${s.keypadHeightPercent.round()}%',
                    onChanged: (v) => controller
                        .updateSettings(s.copyWith(keypadHeightPercent: v)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------- Appearance Settings ----------------
class _AppearanceSettingsPage extends StatefulWidget {
  final AppController controller;
  const _AppearanceSettingsPage({required this.controller});

  @override
  State<_AppearanceSettingsPage> createState() =>
      _AppearanceSettingsPageState();
}

class _AppearanceSettingsPageState extends State<_AppearanceSettingsPage> {
  bool _editingDarkSlot = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _editColor(
    String label,
    int currentColor,
    CalcThemeColors Function(CalcThemeColors base, int newColor) updater,
  ) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (_) => ColorPickerDialog(
        title: label,
        initialColor: currentColor,
      ),
    );
    if (picked == null) return;
    final s = widget.controller.settings;
    if (_editingDarkSlot) {
      await widget.controller
          .updateSettings(s.copyWith(darkTheme: updater(s.darkTheme, picked)));
    } else {
      await widget.controller.updateSettings(
          s.copyWith(lightTheme: updater(s.lightTheme, picked)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.settings;
    final activeTheme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final editingTheme = _editingDarkSlot ? s.darkTheme : s.lightTheme;

    Widget colorRow(
      String label,
      int colorVal,
      CalcThemeColors Function(CalcThemeColors base, int c) updater,
    ) {
      return ListTile(
        title: Text(label),
        trailing: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Color(colorVal),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade400),
          ),
        ),
        onTap: () => _editColor(label, colorVal, updater),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(activeTheme.actionBarBg),
        foregroundColor: Color(activeTheme.actionBarText),
        title: const Text('Appearance Settings'),
      ),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Theme Mode'),
            subtitle: Text(switch (s.appThemeMode) {
              AppThemeMode.light => 'Light Mode',
              AppThemeMode.dark => 'Dark Mode',
              AppThemeMode.system => 'Follow System',
            }),
            onTap: () async {
              final v = await _pickOption<AppThemeMode>(
                context,
                'Theme Mode',
                const [
                  _Opt(AppThemeMode.light, 'Light Mode'),
                  _Opt(AppThemeMode.dark, 'Dark Mode'),
                  _Opt(AppThemeMode.system, 'Follow System'),
                ],
                s.appThemeMode,
              );
              if (v != null) {
                widget.controller.updateSettings(s.copyWith(appThemeMode: v));
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Edit Light Theme')),
                ButtonSegment(value: true, label: Text('Edit Dark Theme')),
              ],
              selected: {_editingDarkSlot},
              onSelectionChanged: (sel) =>
                  setState(() => _editingDarkSlot = sel.first),
            ),
          ),
          ListTile(
            title: const Text('Theme Preset'),
            subtitle: Text(editingTheme.presetName),
            onTap: () async {
              final picked = await showDialog<CalcThemeColors>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Choose Theme Template'),
                  content: SizedBox(
                    width: double.maxFinite,
                    height: 360,
                    child: ListView(
                      children: CalcThemePresets.allPresets
                          .map((p) => ListTile(
                                leading: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Theme.of(ctx)
                                          .colorScheme
                                          .outlineVariant,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: CircleAvatar(
                                    backgroundColor: Color(p.actionBarBg),
                                    radius: 14,
                                  ),
                                ),
                                title: Text(p.presetName),
                                onTap: () => Navigator.of(ctx).pop(p),
                              ))
                          .toList(),
                    ),
                  ),
                ),
              );
              if (picked != null) {
                if (_editingDarkSlot) {
                  await widget.controller
                      .updateSettings(s.copyWith(darkTheme: picked));
                } else {
                  await widget.controller
                      .updateSettings(s.copyWith(lightTheme: picked));
                }
              }
            },
          ),
          const Divider(),
          colorRow('Action Bar background color', editingTheme.actionBarBg,
              (b, c) => b.copyWith(actionBarBg: c)),
          colorRow('Action Bar text color', editingTheme.actionBarText,
              (b, c) => b.copyWith(actionBarText: c)),
          colorRow(
              'Side Menu Header background color',
              editingTheme.sideMenuHeaderBg,
              (b, c) => b.copyWith(sideMenuHeaderBg: c)),
          colorRow(
              'Side Menu Header text color',
              editingTheme.sideMenuHeaderText,
              (b, c) => b.copyWith(sideMenuHeaderText: c)),
          colorRow('Side Menu background color', editingTheme.sideMenuBg,
              (b, c) => b.copyWith(sideMenuBg: c)),
          colorRow('Side Menu text color', editingTheme.sideMenuText,
              (b, c) => b.copyWith(sideMenuText: c)),
          colorRow('Editor background color', editingTheme.editorBg,
              (b, c) => b.copyWith(editorBg: c)),
          colorRow('Editor text color', editingTheme.editorText,
              (b, c) => b.copyWith(editorText: c)),
          colorRow('Editor word/memo color', editingTheme.editorWordText,
              (b, c) => b.copyWith(editorWordText: c)),
          colorRow('Editor text color for negative value',
              editingTheme.editorNegativeText,
              (b, c) => b.copyWith(editorNegativeText: c)),
          colorRow('Line No background color', editingTheme.lineNoBg,
              (b, c) => b.copyWith(lineNoBg: c)),
          colorRow('Line No text color', editingTheme.lineNoText,
              (b, c) => b.copyWith(lineNoText: c)),
          colorRow('Ruled line color', editingTheme.ruledLineColor,
              (b, c) => b.copyWith(ruledLineColor: c)),
          colorRow('Caret row highlighting color', editingTheme.caretRowBg,
              (b, c) => b.copyWith(caretRowBg: c)),
          colorRow('Frame color', editingTheme.frameColor,
              (b, c) => b.copyWith(frameColor: c)),
          colorRow('Keypad menu color', editingTheme.keypadMenuColor,
              (b, c) => b.copyWith(keypadMenuColor: c)),
          colorRow('Button background color', editingTheme.buttonBg,
              (b, c) => b.copyWith(buttonBg: c)),
          colorRow('Secondary button background color',
              editingTheme.secondaryButtonBg,
              (b, c) => b.copyWith(secondaryButtonBg: c)),
          colorRow('Button border color', editingTheme.buttonBorder,
              (b, c) => b.copyWith(buttonBorder: c)),
          colorRow('Button text color', editingTheme.buttonText,
              (b, c) => b.copyWith(buttonText: c)),
          colorRow('Swipe Effect color', editingTheme.swipeEffectColor,
              (b, c) => b.copyWith(swipeEffectColor: c)),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Restore Defaults'),
            onTap: () {
              widget.controller.updateSettings(s.copyWith(
                lightTheme: CalcThemePresets.defaultBlue,
                darkTheme: CalcThemePresets.darkMonokai,
              ));
            },
          ),
        ],
      ),
    );
  }
}

// ---------------- Floating Widget Settings ----------------
class _FloatingWidgetSettingsPage extends StatelessWidget {
  final AppController controller;
  const _FloatingWidgetSettingsPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.settings;
        final theme = s.activeTheme(
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

        return Scaffold(
          appBar: AppBar(
            backgroundColor: Color(theme.actionBarBg),
            foregroundColor: Color(theme.actionBarText),
            title: const Text('Floating Widget'),
          ),
          body: ListView(
            children: [
              SwitchListTile(
                title: const Text('Enable Floating Widget'),
                subtitle: Text(
                  kIsWeb
                      ? 'In-app draggable floating overlay calculator'
                      : 'Translucent overlay calculator',
                ),
                value: kIsWeb
                    ? (s.floatingWidgetEnabled ||
                        controller.inAppFloatingVisible)
                    : s.floatingWidgetEnabled,
                onChanged: (v) async {
                  await controller.setFloatingWidgetEnabled(v);
                  if (v && FloatingWidgetServiceBridge.isAndroidNative) {
                    final has =
                        await FloatingWidgetServiceBridge.hasOverlayPermission();
                    if (!has) {
                      await FloatingWidgetServiceBridge
                          .requestOverlayPermission();
                    }
                  }
                },
              ),
              ListTile(
                title: const Text('Opacity'),
                subtitle: Slider(
                  value: s.floatingWidgetOpacity,
                  min: 0.35,
                  max: 1.0,
                  divisions: 13,
                  label: '${(s.floatingWidgetOpacity * 100).round()}%',
                  onChanged: (v) => controller
                      .updateSettings(s.copyWith(floatingWidgetOpacity: v)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton.icon(
                  key: const Key('open_floating_widget_now_btn'),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open Floating Widget Now'),
                  onPressed: () {
                    if (FloatingWidgetServiceBridge.isAndroidNative) {
                      () async {
                        final has = await FloatingWidgetServiceBridge
                            .hasOverlayPermission();
                        if (!has) {
                          await FloatingWidgetServiceBridge
                              .requestOverlayPermission();
                          return;
                        }
                        await FloatingWidgetServiceBridge
                            .showSystemFloatingWidget(
                          opacity: s.floatingWidgetOpacity,
                          currentText: controller.currentText,
                        );
                      }();
                    } else {
                      controller.toggleInAppFloatingWidget(true);
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------- Security Settings ----------------
class _SecuritySettingsPage extends StatelessWidget {
  final AppController controller;
  const _SecuritySettingsPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final theme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Passcode Security'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Require Passcode on Startup'),
            value: s.passcodeEnabled,
            onChanged: (v) async {
              if (v) {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PasscodeScreen(
                      controller: controller,
                      isSetupMode: true,
                    ),
                  ),
                );
              } else {
                await controller.updateSettings(
                    s.copyWith(passcodeEnabled: false, passcode: ''));
              }
            },
          ),
          if (s.passcodeEnabled) ...[
            ListTile(
              title: const Text('Change Passcode'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PasscodeScreen(
                    controller: controller,
                    isSetupMode: true,
                  ),
                ),
              ),
            ),
            SwitchListTile(
              title: const Text('Use Biometric Authentication'),
              value: s.biometricEnabled,
              onChanged: (v) =>
                  controller.updateSettings(s.copyWith(biometricEnabled: v)),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------- File Settings ----------------
class _FileSettingsPage extends StatelessWidget {
  final AppController controller;
  const _FileSettingsPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final theme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('File Settings'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Ellipt a long filename'),
            value: s.ellipsizeLongFilename,
            onChanged: (v) =>
                controller.updateSettings(s.copyWith(ellipsizeLongFilename: v)),
          ),
          ListTile(
            title: const Text('Number of saving drafts'),
            subtitle: Text('${s.maxDrafts}'),
            onTap: () async {
              final v = await _pickOption<int>(
                context,
                'Max Drafts',
                const [
                  _Opt(10, '10'),
                  _Opt(25, '25'),
                  _Opt(50, '50'),
                  _Opt(100, '100'),
                ],
                s.maxDrafts,
              );
              if (v != null) {
                controller.updateSettings(s.copyWith(maxDrafts: v));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _Opt<T> {
  final T value;
  final String label;
  const _Opt(this.value, this.label);
}

Future<T?> _pickOption<T>(
  BuildContext context,
  String title,
  List<_Opt<T>> options,
  T current,
) {
  return showDialog<T>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: options
              .map((o) => ListTile(
                    leading: Icon(
                      o.value == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: o.value == current
                          ? const Color(0xFFFF9500)
                          : Colors.grey,
                    ),
                    title: Text(o.label),
                    onTap: () => Navigator.of(ctx).pop(o.value),
                  ))
              .toList(),
        ),
      ),
    ),
  );
}

Future<String?> _promptString(
    BuildContext context, String title, String initial) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: ctrl, autofocus: true),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('CANCEL')),
        ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('OK')),
      ],
    ),
  );
}

class _PrivacyPolicyPage extends StatelessWidget {
  final AppController controller;
  const _PrivacyPolicyPage({required this.controller});

  static const String _policyUrl =
      'https://github.com/krishnareddysajjala0-pixel/Smart-Calc/blob/main/play_store/PRIVACY_POLICY.md';

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final theme = s.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    Widget section(String heading, String body) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: theme.readableAccent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(body, style: const TextStyle(fontSize: 13.5, height: 1.4)),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Privacy Policy'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Smart Calc (com.krish.calc)',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Online URL: $_policyUrl',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Open Online Policy'),
                          onPressed: () async {
                            final opened = await SoundHapticService
                                .openExternalUrl(_policyUrl);
                            if (!opened && context.mounted) {
                              await Clipboard.setData(
                                  const ClipboardData(text: _policyUrl));
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text(
                                          'Policy URL copied to clipboard')),
                                );
                              }
                            }
                          },
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Copy URL'),
                          onPressed: () async {
                            await Clipboard.setData(
                                const ClipboardData(text: _policyUrl));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Policy URL copied to clipboard')),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            section(
              '1. Overview',
              'Smart Calc respects your privacy. All notes, calculations, custom variables, user-defined functions, folders, version histories, and settings are stored locally on your device. Smart Calc does not contain third-party analytics SDKs, advertising SDKs, or user-tracking mechanisms.',
            ),
            section(
              '2. Local Storage & Passcode',
              'Calculator notes, folders, and preferences stay on your device. If biometric unlock is enabled, authentication is handled by the Android BiometricPrompt API; biometric templates are never accessed or transmitted.',
            ),
            section(
              '3. Currency Exchange Requests',
              'Refreshing currency conversion rates fetches public exchange rate feeds from open.er-api.com and CoinGecko without sending personal data, notes, or device identifiers.',
            ),
            section(
              '4. Optional Permissions',
              'Microphone access is used only when you tap Voice Typing or Record Voice Note (recorded audio clips are stored locally alongside your notes). Overlay/Foreground Service permissions (Floating Widget), Vibration, and Wake Lock are used only when you explicitly turn on those features in Settings.',
            ),
          ],
        ),
      ),
    );
  }
}
