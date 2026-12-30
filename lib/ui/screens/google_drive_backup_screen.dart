import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../config/google_drive_config.dart';
import '../../state/app_controller.dart';

/// Google Drive folder mirror, auto-backup, and reinstall restore screen.
class GoogleDriveBackupScreen extends StatefulWidget {
  final AppController controller;

  const GoogleDriveBackupScreen({super.key, required this.controller});

  @override
  State<GoogleDriveBackupScreen> createState() =>
      _GoogleDriveBackupScreenState();
}

class _GoogleDriveBackupScreenState extends State<GoogleDriveBackupScreen> {
  late final TextEditingController _clientIdCtrl;
  bool _setupExpanded = false;

  @override
  void initState() {
    super.initState();
    _clientIdCtrl = TextEditingController(
      text: widget.controller.settings.googleDriveCustomClientId,
    );
  }

  @override
  void dispose() {
    _clientIdCtrl.dispose();
    super.dispose();
  }

  void _copyValue(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $label')),
    );
  }

  Future<void> _handleConnect() async {
    final session = await widget.controller.connectGoogleDrive();
    if (!mounted) return;
    if (session != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected to Google Drive (${session.email})')),
      );
      if (widget.controller.shouldOfferInitialDriveRestore) {
        await _promptRestoreDialog();
      }
    } else if (widget.controller.driveConfigMissing) {
      setState(() => _setupExpanded = true);
    }
  }

  Future<void> _handleBackupNow() async {
    final res = await widget.controller.syncToGoogleDriveNow(interactive: true);
    if (!mounted) return;
    if (res != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Backed up ${res.folderCount} folder(s), ${res.fileCount} file(s)'
            '${res.voiceCount > 0 ? ', ${res.voiceCount} voice clip(s)' : ''} to Google Drive.',
          ),
        ),
      );
    }
  }

  Future<void> _promptRestoreDialog() async {
    final summary =
        await widget.controller.checkRemoteDriveBackup(interactive: true);
    if (!mounted) return;
    if (summary == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.driveLastError ??
                'No Smart Calc backup found in this Google Drive account yet.',
          ),
        ),
      );
      return;
    }

    bool restoreSettings = summary.hasSettings;
    bool replaceExisting = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Restore from Google Drive'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Found backup in "Smart Calc Backup":\n'
                  '• ${summary.folderCount} folder(s)\n'
                  '• ${summary.fileCount} saved file(s)\n'
                  '• ${summary.draftCount} draft(s)'
                  '${summary.voiceCount > 0 ? '\n• ${summary.voiceCount} voice clip(s)' : ''}'
                  '${summary.backedUpAt != null ? '\n• Saved: ${DateFormat('MMM d, y • h:mm a').format(summary.backedUpAt!)}' : ''}',
                  style: const TextStyle(height: 1.45),
                ),
                const SizedBox(height: 12),
                if (summary.hasSettings)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: restoreSettings,
                    title: const Text('Restore settings, themes & custom keypads'),
                    onChanged: (v) =>
                        setDlg(() => restoreSettings = v ?? true),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: replaceExisting,
                  title: const Text('Replace local files instead of merging'),
                  onChanged: (v) => setDlg(() => replaceExisting = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              key: const Key('confirm_drive_restore_btn'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('RESTORE NOW'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final payload = await widget.controller.restoreFromGoogleDrive(
      restoreSettings: restoreSettings,
      replaceExisting: replaceExisting,
      interactive: true,
    );
    if (!mounted) return;
    if (payload != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${payload.folders.length} folder(s) and ${payload.files.where((f) => !f.isDeleted).length} file(s)'
            '${payload.restoredVoiceCount > 0 ? ' with ${payload.restoredVoiceCount} voice clip(s)' : ''}.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final s = ctrl.settings;
        final theme = s.activeTheme(
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        final m = ctrl.driveMapping;
        final connected = ctrl.isDriveConnected;
        final busy =
            ctrl.isDriveSyncing || ctrl.isDriveRestoring || ctrl.isDriveConnecting;

        return Scaffold(
          key: const Key('google_drive_backup_screen'),
          appBar: AppBar(
            backgroundColor: Color(theme.actionBarBg),
            foregroundColor: Color(theme.actionBarText),
            title: const Text('Google Drive Backup'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: (connected
                                    ? const Color(0xFF1E8E3E)
                                    : theme.readableAccent)
                                .withAlpha(32),
                            child: Icon(
                              connected
                                  ? Icons.cloud_done_rounded
                                  : Icons.add_to_drive_rounded,
                              color: connected
                                  ? const Color(0xFF1E8E3E)
                                  : theme.readableAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  connected
                                      ? (m.accountDisplayName?.isNotEmpty == true
                                          ? m.accountDisplayName!
                                          : 'Google Drive Connected')
                                      : 'Mirrored Folder Backup',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  connected
                                      ? m.accountEmail!
                                      : 'Creates matching folders in "Smart Calc Backup" on your Google Drive',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (connected)
                            TextButton(
                              key: const Key('drive_disconnect_btn'),
                              onPressed: busy ? null : ctrl.disconnectGoogleDrive,
                              child: const Text('Disconnect'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (!connected)
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const Key('drive_connect_btn'),
                            onPressed: busy ? null : _handleConnect,
                            icon: ctrl.isDriveConnecting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              ctrl.isDriveConnecting
                                  ? 'Connecting...'
                                  : 'Connect Google Drive',
                            ),
                          ),
                        )
                      else ...[
                        if (m.lastBackupAt != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withAlpha(110),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Last backup: ${DateFormat('MMM d, y • h:mm a').format(m.lastBackupAt!)}\n'
                              'Synced: ${m.lastFolderCount} folder(s) • ${m.lastFileCount} file(s)'
                              '${m.lastVoiceCount > 0 ? ' • ${m.lastVoiceCount} voice clip(s)' : ''}',
                              style: const TextStyle(fontSize: 12.5, height: 1.4),
                            ),
                          )
                        else
                          Text(
                            'Connected. Tap "Back Up Now" to create folders in Drive, or "Restore Data" to recover an older backup.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                key: const Key('drive_backup_now_btn'),
                                onPressed: busy ? null : _handleBackupNow,
                                icon: ctrl.isDriveSyncing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.cloud_upload_outlined),
                                label: Text(
                                  ctrl.isDriveSyncing
                                      ? 'Backing up...'
                                      : 'Back Up Now',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const Key('drive_restore_now_btn'),
                                onPressed: busy ? null : _promptRestoreDialog,
                                icon: ctrl.isDriveRestoring
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.cloud_download_outlined),
                                label: Text(
                                  ctrl.isDriveRestoring
                                      ? 'Restoring...'
                                      : 'Restore Data',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (ctrl.driveLastError != null) ...[
                const SizedBox(height: 10),
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    title: Text(
                      ctrl.driveLastError!,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                    trailing: ctrl.driveNeedsReconnect
                        ? TextButton(
                            onPressed: busy ? null : _handleConnect,
                            child: const Text('RECONNECT'),
                          )
                        : null,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('drive_auto_backup_switch'),
                title: const Text('Auto-backup folders, notes & voice'),
                subtitle: const Text(
                  'Automatically mirrors saved notes, folders, drafts, and voice clips to Google Drive after changes',
                ),
                value: s.googleDriveAutoBackup,
                onChanged: (v) async {
                  if (v && !connected) {
                    await _handleConnect();
                    return;
                  }
                  await ctrl
                      .updateSettings(s.copyWith(googleDriveAutoBackup: v));
                },
              ),
              SwitchListTile(
                key: const Key('drive_include_settings_switch'),
                title: const Text('Include settings & custom keypads'),
                subtitle: const Text(
                  'Also back up themes, currencies, custom functions, and keypad layout',
                ),
                value: s.googleDriveIncludeSettings,
                onChanged: (v) => ctrl.updateSettings(
                    s.copyWith(googleDriveIncludeSettings: v)),
              ),
              const Divider(height: 24),
              ExpansionTile(
                key: const Key('drive_oauth_setup_tile'),
                initiallyExpanded: _setupExpanded || ctrl.driveConfigMissing,
                leading: const Icon(Icons.vpn_key_outlined),
                title: const Text('Google Cloud OAuth Setup Info'),
                subtitle: Text(
                  GoogleDriveConfig.resolveWebClientId(
                              s.googleDriveCustomClientId)
                          .isEmpty
                      ? 'Optional Web Client ID override & Android SHA-1 details'
                      : 'Web OAuth Client ID configured',
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  _copyRow(
                    'Android Package',
                    GoogleDriveConfig.androidPackageName,
                  ),
                  _copyRow('Upload SHA-1', GoogleDriveConfig.uploadKeySha1),
                  _copyRow('Debug SHA-1', GoogleDriveConfig.debugKeySha1),
                  _copyRow('Web Origin', GoogleDriveConfig.webOrigin),
                  _copyRow('Drive Scope', GoogleDriveConfig.driveFileScope),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('drive_custom_client_id_field'),
                    controller: _clientIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Web OAuth Client ID (optional override)',
                      hintText: 'xxxx.apps.googleusercontent.com',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      key: const Key('drive_save_client_id_btn'),
                      onPressed: () async {
                        await ctrl.updateSettings(
                          s.copyWith(
                            googleDriveCustomClientId:
                                _clientIdCtrl.text.trim(),
                          ),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Saved OAuth Client ID')),
                        );
                      },
                      child: const Text('Save Client ID'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _copyRow(String label, String value) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 12.5)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.copy_rounded, size: 18),
        tooltip: 'Copy $label',
        onPressed: () => _copyValue(label, value),
      ),
    );
  }
}
