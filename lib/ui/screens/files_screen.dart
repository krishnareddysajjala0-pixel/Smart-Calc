import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../engine/calc_engine.dart';
import '../../models/app_settings.dart';
import '../../models/note_models.dart';
import '../../services/note_export_service.dart';
import '../../services/sound_haptic_service.dart';
import '../../state/app_controller.dart';
import 'google_drive_backup_screen.dart';

class FilesScreen extends StatefulWidget {
  final AppController controller;
  final int initialTab;

  const FilesScreen({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  String? _activeFolderId;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _searchCtrl.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _createFolderDialog() async {
    final ctrl = TextEditingController();
    String? errorText;
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Folder'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            onChanged: (_) {
              if (errorText != null) setDlg(() => errorText = null);
            },
            decoration: InputDecoration(
              labelText: 'Folder Name',
              errorText: errorText,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
                onPressed: () {
                  final next = ctrl.text.trim();
                  if (next.isEmpty) {
                    setDlg(() => errorText = 'Folder name cannot be empty');
                    return;
                  }
                  Navigator.of(ctx).pop(next);
                },
                child: const Text('CREATE')),
          ],
        ),
      ),
    );
    if (name != null && name.isNotEmpty) {
      await widget.controller.createFolder(name, parentId: _activeFolderId);
    }
  }

  Future<void> _showVersionHistory(SavedNoteFile file) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Version History — ${file.title}'),
        content: SizedBox(
          width: double.maxFinite,
          height: 340,
          child: file.history.isEmpty
              ? const Center(child: Text('No saved history snapshots yet.'))
              : ListView.separated(
                  itemCount: file.history.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final v = file.history[i];
                    final ts =
                        DateFormat('yyyy-MM-dd HH:mm:ss').format(v.savedAt);
                    final preview = v.content
                        .replaceAll('\n', ' • ')
                        .trim();
                    return ListTile(
                      dense: true,
                      title: Text(ts,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        preview.isEmpty ? '(empty)' : preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: TextButton(
                        child: const Text('RESTORE'),
                        onPressed: () async {
                          await widget.controller.restoreFileVersion(file, v);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Restored version from $ts')),
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CLOSE')),
        ],
      ),
    );
  }

  Future<void> _renameFileDialog(SavedNoteFile file) async {
    final ctrl = TextEditingController(text: file.title);
    String? errorText;
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Rename File'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            onChanged: (_) {
              if (errorText != null) setDlg(() => errorText = null);
            },
            decoration: InputDecoration(
              labelText: 'File Name',
              errorText: errorText,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('CANCEL')),
            ElevatedButton(
                onPressed: () {
                  final trimmed = ctrl.text.trim();
                  if (trimmed.isEmpty) {
                    setDlg(() => errorText = 'File name cannot be empty');
                    return;
                  }
                  Navigator.of(ctx).pop(trimmed);
                },
                child: const Text('RENAME')),
          ],
        ),
      ),
    );
    if (next != null && next.isNotEmpty) {
      await widget.controller.renameFile(file.id, next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Color(theme.actionBarBg),
        foregroundColor: Color(theme.actionBarText),
        title: const Text('Files & History'),
        actions: [
          IconButton(
            key: const Key('files_drive_backup_btn'),
            tooltip: 'Google Drive Backup & Restore',
            icon: widget.controller.isDriveSyncing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(theme.actionBarText),
                    ),
                  )
                : Icon(
                    widget.controller.isDriveConnected
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_upload_outlined,
                  ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => GoogleDriveBackupScreen(
                  controller: widget.controller,
                ),
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Color(theme.actionBarText),
          unselectedLabelColor: Color(theme.actionBarText).withAlpha(180),
          indicatorColor: Color(theme.actionBarText),
          labelPadding: const EdgeInsets.symmetric(horizontal: 6),
          tabs: const [
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Saved Files'),
              ),
            ),
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Drafts'),
              ),
            ),
            Tab(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Trash / Recover'),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _tabCtrl.index == 0
          ? FloatingActionButton(
              backgroundColor: theme.readableAccent,
              foregroundColor: theme.readableAccentForeground,
              onPressed: _createFolderDialog,
              tooltip: 'New Folder',
              child: const Icon(Icons.create_new_folder),
            )
          : null,
      body: SafeArea(
        top: false,
        child: TabBarView(
          controller: _tabCtrl,
          children: [
            _buildSavedFilesTab(),
            _buildDraftsTab(),
            _buildTrashTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedFilesTab() {
    final query = _searchQuery.trim().toLowerCase();
    final isSearching = query.isNotEmpty;
    final childFolders = widget.controller.folders
        .where((f) => isSearching
            ? f.name.toLowerCase().contains(query)
            : f.parentId == _activeFolderId)
        .toList();
    final files = widget.controller.activeFiles
        .where((f) {
          if (isSearching) {
            return f.title.toLowerCase().contains(query) ||
                f.content.toLowerCase().contains(query);
          }
          return f.folderId == _activeFolderId;
        })
        .toList()
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });

    NoteFolder? currentFolder;
    if (_activeFolderId != null) {
      for (final f in widget.controller.folders) {
        if (f.id == _activeFolderId) currentFolder = f;
      }
    }

    final evalByFileId = <String, SheetEvalResult>{};
    double combinedFolderTotal = 0.0;
    int numericFileCount = 0;
    for (final file in files) {
      if (file.content.trim().isEmpty) continue;
      final eval = widget.controller.calcEngine.evaluateSheet(
        text: file.content,
        settings: widget.controller.settings,
        userConstants: widget.controller.userConstants,
        userFunctions: widget.controller.userFunctions,
      );
      evalByFileId[file.id] = eval;
      if (!eval.total.isNaN && !eval.total.isInfinite) {
        combinedFolderTotal += eval.total;
        numericFileCount++;
      }
    }
    final formattedFolderTotal = numericFileCount > 0
        ? CalcEngine.formatNumber(
            combinedFolderTotal,
            widget.controller.settings,
          )
        : '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            key: const Key('files_search_field'),
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search files, notes & totals...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        if (_activeFolderId != null && !isSearching)
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_upward),
              title: Text('Folder: ${currentFolder?.name ?? ''}'),
              subtitle: const Text('Tap to go up'),
              onTap: () =>
                  setState(() => _activeFolderId = currentFolder?.parentId),
            ),
          ),
        if (numericFileCount > 0)
          Container(
            key: const Key('files_folder_total_banner'),
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 2),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFF9500).withAlpha(24),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFFF9500).withAlpha(75),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calculate_outlined,
                  size: 18,
                  color: Color(0xFFE67E00),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    currentFolder != null
                        ? '${currentFolder.name} Total ($numericFileCount ${numericFileCount == 1 ? 'sheet' : 'sheets'})'
                        : 'Combined Folder Total ($numericFileCount ${numericFileCount == 1 ? 'sheet' : 'sheets'})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formattedFolderTotal,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFE67E00),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: (childFolders.isEmpty && files.isEmpty)
              ? Center(
                  child: Text(isSearching
                      ? 'No notes match "$query".'
                      : 'No saved files or folders here yet.'),
                )
              : ListView(
                  children: [
                    ...childFolders.map(
                      (folder) => ListTile(
                        leading: const Icon(Icons.folder,
                            color: Color(0xFFFF9500)),
                        title: Text(folder.name,
                            style: const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: Text(
                          '${widget.controller.activeFiles.where((f) => f.folderId == folder.id).length} files',
                        ),
                        onTap: () {
                          _searchCtrl.clear();
                          setState(() {
                            _searchQuery = '';
                            _activeFolderId = folder.id;
                          });
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (act) async {
                            if (act == 'copy') {
                              await widget.controller.copyFolder(folder);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          'Copied folder "${folder.name}"')),
                                );
                              }
                            } else if (act == 'delete') {
                              await widget.controller.deleteFolder(folder.id);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'copy', child: Text('Copy Folder')),
                            PopupMenuItem(
                                value: 'delete', child: Text('Delete Folder')),
                          ],
                        ),
                      ),
                    ),
                    ...files.map(
                      (file) {
                        final totalPreview =
                            evalByFileId[file.id]?.formattedTotal;
                        return ListTile(
                          leading: Icon(
                            file.voiceMemos.isNotEmpty
                                ? Icons.audio_file_outlined
                                : Icons.description_outlined,
                            color: (file.isPinned || file.voiceMemos.isNotEmpty)
                                ? const Color(0xFFFF9500)
                                : null,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  file.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: file.isPinned
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (totalPreview != null &&
                                  totalPreview.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF9500)
                                        .withAlpha(28),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Total: $totalPreview',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFE67E00),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            'Updated ${DateFormat('MMM d, HH:mm').format(file.updatedAt)} • ${file.history.length} ${file.history.length == 1 ? 'version' : 'versions'}${file.voiceMemos.isNotEmpty ? ' • ${file.voiceMemos.length} audio' : ''}',
                          ),
                          onTap: () async {
                            await widget.controller.openFile(file);
                            if (mounted) Navigator.of(context).pop();
                          },
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  file.isPinned
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: 19,
                                  color: file.isPinned
                                      ? const Color(0xFFFF9500)
                                      : null,
                                ),
                                tooltip: file.isPinned ? 'Unpin' : 'Pin to top',
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(
                                    minWidth: 32, minHeight: 32),
                                onPressed: () =>
                                    widget.controller.togglePinFile(file.id),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (act) async {
                                  if (act == 'pin') {
                                    await widget.controller
                                        .togglePinFile(file.id);
                                  } else if (act == 'duplicate') {
                                    await widget.controller.duplicateFile(file);
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Duplicated "${file.title}"',
                                          ),
                                        ),
                                      );
                                    }
                                  } else if (act == 'share_png') {
                                    await _shareSavedFileAsFormat(
                                      file,
                                      NoteExportFormat.png,
                                    );
                                  } else if (act == 'share_pdf') {
                                    await _shareSavedFileAsFormat(
                                      file,
                                      NoteExportFormat.pdf,
                                    );
                                  } else if (act == 'whatsapp') {
                                    await _handleSavedFileWhatsApp(file);
                                  } else if (act == 'history') {
                                    await _showVersionHistory(file);
                                  } else if (act == 'rename') {
                                    await _renameFileDialog(file);
                                  } else if (act == 'delete') {
                                    await widget.controller
                                        .softDeleteFile(file.id);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'pin',
                                    child: Row(
                                      children: [
                                        Icon(
                                          file.isPinned
                                              ? Icons.push_pin_rounded
                                              : Icons.push_pin_outlined,
                                          size: 18,
                                          color: const Color(0xFFFF9500),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(file.isPinned
                                            ? 'Unpin from Top'
                                            : 'Pin to Top'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'whatsapp',
                                    child: Row(
                                      children: [
                                        Icon(Icons.chat_rounded,
                                            size: 18, color: Color(0xFF25D366)),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Share to WhatsApp',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'share_png',
                                    child: Row(
                                      children: [
                                        Icon(Icons.image_outlined, size: 18),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Share as Image (PNG)',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'share_pdf',
                                    child: Row(
                                      children: [
                                        Icon(Icons.picture_as_pdf_outlined,
                                            size: 18),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Share as PDF',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'duplicate',
                                    child: Row(
                                      children: [
                                        Icon(Icons.content_copy_rounded,
                                            size: 18),
                                        SizedBox(width: 8),
                                        Text('Duplicate'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                      value: 'history',
                                      child: Text('Version History')),
                                  const PopupMenuItem(
                                      value: 'rename', child: Text('Rename')),
                                  const PopupMenuItem(
                                      value: 'delete', child: Text('Delete')),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildDraftsTab() {
    final drafts = widget.controller.drafts;
    if (drafts.isEmpty) {
      return const Center(child: Text('No drafts saved yet.'));
    }
    return ListView.separated(
      itemCount: drafts.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final d = drafts[i];
        return ListTile(
          leading: Icon(
            d.voiceMemos.isNotEmpty
                ? Icons.mic_none_rounded
                : Icons.edit_note,
          ),
          title: Text(d.previewTitle,
              maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${DateFormat('yyyy-MM-dd HH:mm').format(d.updatedAt)}${d.voiceMemos.isNotEmpty ? ' • ${d.voiceMemos.length} audio' : ''}',
          ),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => widget.controller.deleteDraft(d.id),
          ),
          onTap: () async {
            await widget.controller.openDraft(d);
            if (mounted) Navigator.of(context).pop();
          },
        );
      },
    );
  }

  Future<void> _handleSavedFileWhatsApp(SavedNoteFile file) async {
    final pref = widget.controller.settings.whatsAppSharePreference;
    if (file.content.trim().isNotEmpty) {
      if (file.voiceMemos.isEmpty && pref == WhatsAppSharePreference.image) {
        await _directShareSavedFileWhatsApp(file, NoteExportFormat.png);
        return;
      }
      if (file.voiceMemos.isEmpty && pref == WhatsAppSharePreference.pdf) {
        await _directShareSavedFileWhatsApp(file, NoteExportFormat.pdf);
        return;
      }
      final choice = await NoteExportService.pickWhatsAppShareFormat(
        context,
        title: file.title,
        voiceMemoCount: file.voiceMemos.length,
      );
      if (!mounted || choice == null) return;
      if (choice == WhatsAppShareFormat.png) {
        await _shareSavedFileAsFormat(
          file,
          NoteExportFormat.png,
          toWhatsApp: true,
        );
        return;
      }
      if (choice == WhatsAppShareFormat.pdf) {
        await _shareSavedFileAsFormat(
          file,
          NoteExportFormat.pdf,
          toWhatsApp: true,
        );
        return;
      }
    }

    final formatted = file.content.trim().isNotEmpty
        ? widget.controller.exportSavedFileText(file)
        : file.title;
    final audioPaths = file.voiceMemos.map((m) => m.filePath).toList();
    final status = await SoundHapticService.shareFileToWhatsApp(
      title: file.title,
      text: formatted,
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
        text: formatted,
        files: audioPaths.isNotEmpty
            ? audioPaths.map((p) => XFile(p)).toList()
            : null,
        subject: file.title,
      ),
    );
  }

  Future<void> _directShareSavedFileWhatsApp(
    SavedNoteFile file,
    NoteExportFormat fmt,
  ) async {
    final settings = widget.controller.settings;
    final eval = widget.controller.calcEngine.evaluateSheet(
      text: file.content,
      settings: settings,
      userConstants: widget.controller.userConstants,
      userFunctions: widget.controller.userFunctions,
    );
    final status = await NoteExportService.exportAndShareNote(
      format: fmt,
      title: file.title,
      noteText: file.content,
      evalResult: eval,
      settings: settings,
      theme: settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      ),
      calcEngine: widget.controller.calcEngine,
      knownVars: eval.variables.keys.toSet(),
      userConstants: widget.controller.userConstants,
      userFunctions: widget.controller.userFunctions,
      toWhatsApp: true,
      includeTimestamp: settings.exportIncludeDate,
    );
    if (!mounted) return;
    final msg = NoteExportService.statusMessageFor(
      status: status,
      format: fmt,
      title: file.title,
      toWhatsApp: true,
    );
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _shareSavedFileAsFormat(
    SavedNoteFile file,
    NoteExportFormat fmt, {
    bool toWhatsApp = false,
  }) async {
    if (file.content.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Note has no text to export.')),
        );
      }
      return;
    }
    final settings = widget.controller.settings;
    final eval = widget.controller.calcEngine.evaluateSheet(
      text: file.content,
      settings: settings,
      userConstants: widget.controller.userConstants,
      userFunctions: widget.controller.userFunctions,
    );
    await NoteExportService.showExportPreviewSheet(
      context,
      format: fmt,
      title: file.title,
      noteText: file.content,
      evalResult: eval,
      settings: settings,
      theme: settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      ),
      calcEngine: widget.controller.calcEngine,
      knownVars: eval.variables.keys.toSet(),
      userConstants: widget.controller.userConstants,
      userFunctions: widget.controller.userFunctions,
      initialToWhatsApp: toWhatsApp,
      onSavePreferences: (includeDate, businessHeader) async {
        await widget.controller.updateSettings(
          widget.controller.settings.copyWith(
            exportIncludeDate: includeDate,
            exportBusinessHeader: businessHeader,
          ),
        );
      },
    );
  }

  Widget _buildTrashTab() {
    final deleted = widget.controller.deletedFiles;
    if (deleted.isEmpty) {
      return const Center(child: Text('No deleted files to recover.'));
    }
    return ListView.separated(
      itemCount: deleted.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final f = deleted[i];
        return ListTile(
          leading: const Icon(Icons.restore_from_trash),
          title: Text(f.title),
          subtitle: Text(
              '${f.history.length} saved ${f.history.length == 1 ? 'version' : 'versions'}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => widget.controller.recoverDeletedFile(f.id),
                child: const Text('RECOVER'),
              ),
              IconButton(
                icon: const Icon(Icons.delete_forever, color: Colors.red),
                onPressed: () => widget.controller.permanentlyDeleteFile(f.id),
              ),
            ],
          ),
        );
      },
    );
  }
}
