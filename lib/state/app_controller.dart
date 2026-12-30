import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../engine/calc_engine.dart';
import '../engine/currency_converter.dart';
import '../models/app_settings.dart';
import '../models/keypad_models.dart';
import '../models/note_models.dart';
import '../services/floating_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

class UndoEntry {
  final String text;
  final TextSelection selection;
  const UndoEntry(this.text, this.selection);
}

class AppController extends ChangeNotifier {
  final StorageService _storage = StorageService();
  final CurrencyConverterEngine currencyEngine = CurrencyConverterEngine();
  late final CalcEngine calcEngine = CalcEngine(currencyEngine);
  late final VoiceService voiceService = VoiceService()
    ..addListener(_onVoiceServiceChanged);

  bool _loaded = false;
  bool get isLoaded => _loaded;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  List<KeypadPageConfig> _keypads = KeypadActionCatalog.defaultKeypads();
  List<KeypadPageConfig> get keypads => _keypads;
  List<KeypadPageConfig> get enabledKeypads =>
      _keypads.where((k) => k.enabled).toList();

  List<NoteFolder> _folders = [];
  List<NoteFolder> get folders => _folders;

  List<SavedNoteFile> _files = [];
  List<SavedNoteFile> get files => _files;
  List<SavedNoteFile> get activeFiles =>
      _files.where((f) => !f.isDeleted).toList();
  List<SavedNoteFile> get deletedFiles =>
      _files.where((f) => f.isDeleted).toList();

  List<DraftNote> _drafts = [];
  List<DraftNote> get drafts => _drafts;

  List<UserConstant> _userConstants = [];
  List<UserConstant> get userConstants => _userConstants;

  List<UserAction> _userActions = [];
  List<UserAction> get userActions => _userActions;

  List<UserFunction> _userFunctions = [];
  List<UserFunction> get userFunctions => _userFunctions;

  List<UserDefinedList> _userLists = [];
  List<UserDefinedList> get userLists => _userLists;

  String? _currentFileId;
  String? get currentFileId => _currentFileId;

  SavedNoteFile? get currentFile {
    if (_currentFileId == null) return null;
    for (final f in _files) {
      if (f.id == _currentFileId && !f.isDeleted) return f;
    }
    return null;
  }

  String _currentText = '';
  String get currentText => _currentText;

  List<VoiceMemoAttachment> _currentVoiceMemos = [];
  List<VoiceMemoAttachment> get currentVoiceMemos => _currentVoiceMemos;

  bool get hasSaveableContent =>
      _currentText.trim().isNotEmpty || _currentVoiceMemos.isNotEmpty;

  late SheetEvalResult _evalResult = SheetEvalResult(
    lines: const [],
    total: 0,
    highPrecTotal: calcEngine.evaluateSheet(text: '', settings: _settings).highPrecTotal,
    formattedTotal: '₹0',
    variables: const {},
  );
  SheetEvalResult get evalResult => _evalResult;

  final List<UndoEntry> _undoStack = [];
  final List<UndoEntry> _redoStack = [];
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  bool _isLocked = false;
  bool get isLocked => _isLocked;

  bool _inAppFloatingVisible = false;
  bool get inAppFloatingVisible => _inAppFloatingVisible;

  Future<void> init() async {
    final snap = await _storage.loadAll();
    _settings = snap.settings;
    _keypads = snap.keypads;
    _folders = snap.folders;
    _files = snap.files;
    _drafts = snap.drafts;
    _userConstants = snap.userConstants;
    _userActions = snap.userActions;
    _userFunctions = snap.userFunctions;
    _userLists = snap.userLists;
    _currentText = snap.currentNoteText;
    _currentFileId = snap.currentFileId;
    _currentVoiceMemos = List<VoiceMemoAttachment>.from(snap.currentVoiceMemos);
    _isLocked = _settings.passcodeEnabled && _settings.passcode.isNotEmpty;

    currencyEngine.loadCachedRates(snap.cachedRates, snap.ratesUpdatedIso);
    recompute();
    _applyScreenTimeout();
    _loaded = true;
    notifyListeners();

    if (_settings.useCurrencyConverter) {
      final last = currencyEngine.lastUpdated;
      if (last == null || DateTime.now().difference(last).inHours >= 24) {
        refreshCurrencyRates();
      }
    }
  }

  void _onVoiceServiceChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    voiceService.removeListener(_onVoiceServiceChanged);
    voiceService.dispose();
    super.dispose();
  }

  void unlockApp() {
    _isLocked = false;
    notifyListeners();
  }

  Future<void> refreshCurrencyRates() async {
    if (!_settings.useCurrencyConverter) return;
    final ok = await currencyEngine.fetchLiveRates();
    if (ok && currencyEngine.lastUpdated != null) {
      await _storage.saveRates(
          currencyEngine.rates, currencyEngine.lastUpdated!);
      recompute();
      notifyListeners();
    }
  }

  void recompute() {
    _evalResult = calcEngine.evaluateSheet(
      text: _currentText,
      settings: _settings,
      userConstants: _userConstants,
      userFunctions: _userFunctions,
    );
  }

  void updateText(
    String nextText, {
    TextSelection? prevSelection,
    bool recordUndo = true,
    bool autoRemapLineRefs = true,
  }) {
    if (nextText == _currentText) return;
    final prevText = _currentText;

    if (recordUndo) {
      _undoStack.add(UndoEntry(
          prevText, prevSelection ?? TextSelection.collapsed(offset: prevText.length)));
      if (_undoStack.length > 100) _undoStack.removeAt(0);
      _redoStack.clear();
    }

    var finalText = nextText;
    if (autoRemapLineRefs) {
      finalText = CalcEngine.remapLineReferences(
          prevText, nextText, _settings.lineRefSymbol);
    }

    _currentText = finalText;
    recompute();
    _storage.saveCurrentNote(_currentText, _currentFileId);
    FloatingWidgetServiceBridge.syncNoteText(_currentText);
    notifyListeners();
  }

  UndoEntry? undo(TextSelection currentSel) {
    if (_undoStack.isEmpty) return null;
    _redoStack.add(UndoEntry(_currentText, currentSel));
    final prev = _undoStack.removeLast();
    _currentText = prev.text;
    recompute();
    _storage.saveCurrentNote(_currentText, _currentFileId);
    notifyListeners();
    return prev;
  }

  UndoEntry? redo(TextSelection currentSel) {
    if (_redoStack.isEmpty) return null;
    _undoStack.add(UndoEntry(_currentText, currentSel));
    final next = _redoStack.removeLast();
    _currentText = next.text;
    recompute();
    _storage.saveCurrentNote(_currentText, _currentFileId);
    notifyListeners();
    return next;
  }

  void formatCurrentExpression() {
    final formatted = CalcEngine.formatExpressionSheet(_currentText);
    if (formatted != _currentText) {
      updateText(formatted, autoRemapLineRefs: false);
    }
  }

  Future<void> newFile() async {
    if (hasSaveableContent && _currentFileId == null) {
      await _addDraft(_currentText, voiceMemos: _currentVoiceMemos);
    }
    _undoStack.clear();
    _redoStack.clear();
    _currentFileId = null;
    _currentText = '';
    _currentVoiceMemos = [];
    recompute();
    await _storage.saveCurrentNote('', null);
    await _storage.saveCurrentVoiceMemos(const []);
    await voiceService.stopPlayback();
    notifyListeners();
  }

  Future<void> _addDraft(
    String content, {
    List<VoiceMemoAttachment> voiceMemos = const [],
  }) async {
    // Avoid duplicating exact same recent draft
    if (_drafts.isNotEmpty &&
        _drafts.first.content == content &&
        _drafts.first.voiceMemos.length == voiceMemos.length) {
      return;
    }
    final draft = DraftNote(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      content: content,
      updatedAt: DateTime.now(),
      voiceMemos: List<VoiceMemoAttachment>.from(voiceMemos),
    );
    _drafts.insert(0, draft);
    if (_drafts.length > _settings.maxDrafts) {
      _drafts = _drafts.take(_settings.maxDrafts).toList();
    }
    await _storage.saveDrafts(_drafts);
  }

  Future<void> openDraft(DraftNote draft) async {
    if (hasSaveableContent && _currentFileId == null) {
      await _addDraft(_currentText, voiceMemos: _currentVoiceMemos);
    }
    _undoStack.clear();
    _redoStack.clear();
    _currentFileId = null;
    _currentText = draft.content;
    _currentVoiceMemos = List<VoiceMemoAttachment>.from(draft.voiceMemos);
    recompute();
    await _storage.saveCurrentNote(_currentText, null);
    await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    await voiceService.stopPlayback();
    notifyListeners();
  }

  Future<void> deleteDraft(String id) async {
    final removedPaths = _drafts
        .where((d) => d.id == id)
        .expand((d) => d.voiceMemos.map((v) => v.filePath))
        .toList();
    _drafts.removeWhere((d) => d.id == id);
    await _storage.saveDrafts(_drafts);
    await _deleteUnreferencedAudioFiles(removedPaths);
    notifyListeners();
  }

  Future<void> addVoiceMemo(VoiceMemoAttachment memo) async {
    _currentVoiceMemos = [..._currentVoiceMemos, memo];
    await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    if (_currentFileId != null) {
      final f = currentFile;
      if (f != null) {
        await saveCurrentAsFile(f.title, folderId: f.folderId);
        return;
      }
    }
    notifyListeners();
  }

  Future<void> renameVoiceMemo(String memoId, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    _currentVoiceMemos = _currentVoiceMemos
        .map((m) => m.id == memoId ? m.copyWith(title: trimmed) : m)
        .toList();
    await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    if (_currentFileId != null) {
      final f = currentFile;
      if (f != null) {
        await saveCurrentAsFile(f.title, folderId: f.folderId);
        return;
      }
    }
    notifyListeners();
  }

  Future<void> removeVoiceMemo(String memoId) async {
    final paths = _currentVoiceMemos
        .where((m) => m.id == memoId)
        .map((m) => m.filePath)
        .toList();
    _currentVoiceMemos =
        _currentVoiceMemos.where((m) => m.id != memoId).toList();
    await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    if (_currentFileId != null && hasSaveableContent) {
      final f = currentFile;
      if (f != null) {
        await saveCurrentAsFile(f.title, folderId: f.folderId);
      }
    }
    await _deleteUnreferencedAudioFiles(paths);
    notifyListeners();
  }

  bool _isAudioPathReferenced(String filePath) {
    if (_currentVoiceMemos.any((m) => m.filePath == filePath)) return true;
    for (final d in _drafts) {
      if (d.voiceMemos.any((m) => m.filePath == filePath)) return true;
    }
    for (final f in _files) {
      if (f.voiceMemos.any((m) => m.filePath == filePath)) return true;
      for (final h in f.history) {
        if (h.voiceMemos.any((m) => m.filePath == filePath)) return true;
      }
    }
    return false;
  }

  Future<void> _deleteUnreferencedAudioFiles(List<String> candidatePaths) async {
    for (final p in candidatePaths.toSet()) {
      if (!_isAudioPathReferenced(p)) {
        await voiceService.deleteAudioFile(p);
      }
    }
  }

  Future<SavedNoteFile> saveCurrentAsFile(String title, {String? folderId}) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const FormatException('Please enter a file name.');
    }
    if (!hasSaveableContent) {
      throw const FormatException(
          'Cannot save an empty file. Please enter calculations, notes, or record audio first.');
    }
    final memosSnapshot = List<VoiceMemoAttachment>.from(_currentVoiceMemos);
    final now = DateTime.now();
    final existingIdx = _files.indexWhere((f) => f.id == _currentFileId);

    if (existingIdx != -1 && trimmedTitle == _files[existingIdx].title) {
      final old = _files[existingIdx];
      final version = NoteVersion(
        id: now.microsecondsSinceEpoch.toString(),
        savedAt: now,
        content: _currentText,
        voiceMemos: memosSnapshot,
      );
      final updated = old.copyWith(
        content: _currentText,
        folderId: folderId ?? old.folderId,
        updatedAt: now,
        isDeleted: false,
        voiceMemos: memosSnapshot,
        history: [version, ...old.history].take(50).toList(),
      );
      _files[existingIdx] = updated;
      await _storage.saveFiles(_files);
      await _storage.saveCurrentNote(_currentText, updated.id);
      await _storage.saveCurrentVoiceMemos(memosSnapshot);
      notifyListeners();
      return updated;
    }

    final file = SavedNoteFile(
      id: now.microsecondsSinceEpoch.toString(),
      title: trimmedTitle,
      content: _currentText,
      folderId: folderId,
      createdAt: now,
      updatedAt: now,
      voiceMemos: memosSnapshot,
      history: [
        NoteVersion(
          id: '${now.microsecondsSinceEpoch}_v1',
          savedAt: now,
          content: _currentText,
          voiceMemos: memosSnapshot,
        ),
      ],
    );
    _files.insert(0, file);
    _currentFileId = file.id;
    await _storage.saveFiles(_files);
    await _storage.saveCurrentNote(_currentText, file.id);
    await _storage.saveCurrentVoiceMemos(memosSnapshot);
    notifyListeners();
    return file;
  }

  Future<void> quickSaveOpenFile() async {
    if (_currentFileId == null || !hasSaveableContent) return;
    final f = currentFile;
    if (f == null) return;
    await saveCurrentAsFile(f.title, folderId: f.folderId);
  }

  Future<void> openFile(SavedNoteFile file) async {
    if (hasSaveableContent && _currentFileId == null) {
      await _addDraft(_currentText, voiceMemos: _currentVoiceMemos);
    }
    _undoStack.clear();
    _redoStack.clear();
    _currentFileId = file.id;
    _currentText = file.content;
    _currentVoiceMemos = List<VoiceMemoAttachment>.from(file.voiceMemos);
    recompute();
    await _storage.saveCurrentNote(_currentText, _currentFileId);
    await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    await voiceService.stopPlayback();
    notifyListeners();
  }

  Future<void> restoreFileVersion(SavedNoteFile file, NoteVersion version) async {
    final idx = _files.indexWhere((f) => f.id == file.id);
    if (idx == -1) return;
    final now = DateTime.now();
    final versionMemos = List<VoiceMemoAttachment>.from(version.voiceMemos);
    final newVersion = NoteVersion(
      id: now.microsecondsSinceEpoch.toString(),
      savedAt: now,
      content: version.content,
      voiceMemos: versionMemos,
    );
    _files[idx] = _files[idx].copyWith(
      content: version.content,
      updatedAt: now,
      isDeleted: false,
      voiceMemos: versionMemos,
      history: [newVersion, ..._files[idx].history].take(50).toList(),
    );
    if (_currentFileId == file.id) {
      _currentText = version.content;
      _currentVoiceMemos = versionMemos;
      recompute();
      await _storage.saveCurrentNote(_currentText, _currentFileId);
      await _storage.saveCurrentVoiceMemos(_currentVoiceMemos);
    }
    await _storage.saveFiles(_files);
    notifyListeners();
  }

  Future<void> softDeleteFile(String id) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(isDeleted: true);
      if (_currentFileId == id) {
        _currentFileId = null;
        await _storage.saveCurrentNote(_currentText, null);
      }
      await _storage.saveFiles(_files);
      notifyListeners();
    }
  }

  Future<void> recoverDeletedFile(String id) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(isDeleted: false);
      await _storage.saveFiles(_files);
      notifyListeners();
    }
  }

  Future<void> permanentlyDeleteFile(String id) async {
    final removedPaths = <String>[];
    for (final f in _files) {
      if (f.id == id) {
        removedPaths.addAll(f.voiceMemos.map((v) => v.filePath));
        for (final h in f.history) {
          removedPaths.addAll(h.voiceMemos.map((v) => v.filePath));
        }
      }
    }
    _files.removeWhere((f) => f.id == id);
    await _storage.saveFiles(_files);
    await _deleteUnreferencedAudioFiles(removedPaths);
    notifyListeners();
  }

  Future<void> renameFile(String id, String newTitle) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(title: newTitle);
      await _storage.saveFiles(_files);
      notifyListeners();
    }
  }

  Future<void> togglePinFile(String id) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(isPinned: !_files[idx].isPinned);
      await _storage.saveFiles(_files);
      notifyListeners();
    }
  }

  Future<void> createFolder(String name, {String? parentId}) async {
    final folder = NoteFolder(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      parentId: parentId,
      createdAt: DateTime.now(),
    );
    _folders.add(folder);
    await _storage.saveFolders(_folders);
    notifyListeners();
  }

  /// Copy folder (and all files inside it) — CalcNote Pro v2.25.110 feature.
  Future<void> copyFolder(NoteFolder folder) async {
    final now = DateTime.now();
    final newFolder = NoteFolder(
      id: '${now.microsecondsSinceEpoch}_f',
      name: '${folder.name} (Copy)',
      parentId: folder.parentId,
      createdAt: now,
    );
    _folders.add(newFolder);

    final folderFiles =
        _files.where((f) => !f.isDeleted && f.folderId == folder.id).toList();
    for (int i = 0; i < folderFiles.length; i++) {
      final src = folderFiles[i];
      _files.add(SavedNoteFile(
        id: '${now.microsecondsSinceEpoch}_c$i',
        title: src.title,
        content: src.content,
        folderId: newFolder.id,
        createdAt: now,
        updatedAt: now,
        voiceMemos: List<VoiceMemoAttachment>.from(src.voiceMemos),
        history: [
          NoteVersion(
            id: '${now.microsecondsSinceEpoch}_cv$i',
            savedAt: now,
            content: src.content,
            voiceMemos: List<VoiceMemoAttachment>.from(src.voiceMemos),
          )
        ],
      ));
    }

    await _storage.saveFolders(_folders);
    await _storage.saveFiles(_files);
    notifyListeners();
  }

  Future<void> deleteFolder(String folderId) async {
    _folders.removeWhere((f) => f.id == folderId);
    for (int i = 0; i < _files.length; i++) {
      if (_files[i].folderId == folderId) {
        _files[i] = _files[i].copyWith(isDeleted: true, clearFolder: true);
      }
    }
    await _storage.saveFolders(_folders);
    await _storage.saveFiles(_files);
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings next) async {
    _settings = next;
    recompute();
    notifyListeners();
    await _storage.saveSettings(next);
    _applyScreenTimeout();
  }

  Future<void> _applyScreenTimeout() async {
    try {
      if (_settings.noScreenTimeout) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  Future<void> updateKeypads(List<KeypadPageConfig> next) async {
    _keypads = next;
    await _storage.saveKeypads(next);
    notifyListeners();
  }

  Future<void> saveUserConstants(List<UserConstant> list) async {
    _userConstants = list;
    recompute();
    await _storage.saveUserConstants(list);
    notifyListeners();
  }

  Future<void> saveUserActions(List<UserAction> list) async {
    _userActions = list;
    await _storage.saveUserActions(list);
    notifyListeners();
  }

  Future<void> saveUserFunctions(List<UserFunction> list) async {
    _userFunctions = list;
    recompute();
    await _storage.saveUserFunctions(list);
    notifyListeners();
  }

  Future<void> saveUserLists(List<UserDefinedList> list) async {
    _userLists = list;
    await _storage.saveUserLists(list);
    notifyListeners();
  }

  void toggleInAppFloatingWidget([bool? show]) {
    _inAppFloatingVisible = show ?? !_inAppFloatingVisible;
    notifyListeners();
  }

  Future<void> setFloatingWidgetEnabled(bool enabled) async {
    await updateSettings(_settings.copyWith(floatingWidgetEnabled: enabled));
    if (enabled) {
      if (FloatingWidgetServiceBridge.isAndroidNative) {
        final hasPerm =
            await FloatingWidgetServiceBridge.hasOverlayPermission();
        if (hasPerm) {
          await FloatingWidgetServiceBridge.showSystemFloatingWidget(
            opacity: _settings.floatingWidgetOpacity,
            currentText: _currentText,
          );
        }
      }
    } else {
      await FloatingWidgetServiceBridge.hideSystemFloatingWidget();
      _inAppFloatingVisible = false;
      notifyListeners();
    }
  }

  String exportNoteText({bool includeResults = true}) {
    if (!includeResults) return _currentText;
    final sb = StringBuffer();
    for (final line in _evalResult.lines) {
      if (line.hasNumericResult) {
        sb.writeln('${line.rawLine}   = ${line.formattedResult}');
      } else {
        sb.writeln(line.rawLine);
      }
    }
    sb.writeln('-------------------');
    sb.writeln('Total: ${_evalResult.formattedTotal}');
    return sb.toString();
  }

  int countLineItemValuesForLine(int lineIndex) {
    final lines = _currentText.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return 0;
    return calcEngine.countLineItemValues(
      lines[lineIndex],
      settings: _settings,
      variables: _evalResult.variables,
      userConstants: _userConstants,
      userFunctions: _userFunctions,
    );
  }

  String exportSavedFileText(SavedNoteFile file, {bool includeResults = true}) {
    if (!includeResults) return file.content;
    final res = calcEngine.evaluateSheet(
      text: file.content,
      settings: _settings,
      userConstants: _userConstants,
      userFunctions: _userFunctions,
    );
    final sb = StringBuffer();
    sb.writeln(file.title);
    sb.writeln('===================');
    for (final line in res.lines) {
      if (line.hasNumericResult) {
        sb.writeln('${line.rawLine}   = ${line.formattedResult}');
      } else {
        sb.writeln(line.rawLine);
      }
    }
    sb.writeln('-------------------');
    sb.writeln('Total: ${res.formattedTotal}');
    return sb.toString();
  }

  String exportSettingsJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'type': 'krishcalc_settings',
      'version': 1,
      'settings': _settings.toJson(),
      'keypads': _keypads.map((k) => k.toJson()).toList(),
      'userConstants': _userConstants.map((c) => c.toJson()).toList(),
      'userActions': _userActions.map((a) => a.toJson()).toList(),
      'userFunctions': _userFunctions.map((f) => f.toJson()).toList(),
      'userLists': _userLists.map((l) => l.toJson()).toList(),
    });
  }

  Future<bool> importSettingsJson(String raw) async {
    try {
      final map = json.decode(raw) as Map<String, dynamic>;
      if (map['settings'] is Map<String, dynamic>) {
        _settings =
            AppSettings.fromJson(map['settings'] as Map<String, dynamic>);
        await _storage.saveSettings(_settings);
      }
      if (map['keypads'] is List) {
        _keypads = (map['keypads'] as List)
            .map((e) => KeypadPageConfig.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveKeypads(_keypads);
      }
      if (map['userConstants'] is List) {
        _userConstants = (map['userConstants'] as List)
            .map((e) => UserConstant.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveUserConstants(_userConstants);
      }
      if (map['userActions'] is List) {
        _userActions = (map['userActions'] as List)
            .map((e) => UserAction.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveUserActions(_userActions);
      }
      if (map['userFunctions'] is List) {
        _userFunctions = (map['userFunctions'] as List)
            .map((e) => UserFunction.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveUserFunctions(_userFunctions);
      }
      if (map['userLists'] is List) {
        _userLists = (map['userLists'] as List)
            .map((e) => UserDefinedList.fromJson(e as Map<String, dynamic>))
            .toList();
        await _storage.saveUserLists(_userLists);
      }
      recompute();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  String exportFilesBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'type': 'krishcalc_files_backup',
      'version': 1,
      'folders': _folders.map((f) => f.toJson()).toList(),
      'files':
          _files.where((f) => !f.isDeleted).map((f) => f.toJson()).toList(),
    });
  }

  Future<bool> importFilesBackupJson(String raw) async {
    try {
      final map = json.decode(raw) as Map<String, dynamic>;
      if (map['folders'] is List) {
        final importedFolders = (map['folders'] as List)
            .map((e) => NoteFolder.fromJson(e as Map<String, dynamic>))
            .toList();
        final existingIds = _folders.map((f) => f.id).toSet();
        for (final f in importedFolders) {
          if (!existingIds.contains(f.id)) _folders.add(f);
        }
        await _storage.saveFolders(_folders);
      }
      if (map['files'] is List) {
        final importedFiles = (map['files'] as List)
            .map((e) => SavedNoteFile.fromJson(e as Map<String, dynamic>))
            .toList();
        final existingIds = _files.map((f) => f.id).toSet();
        for (final f in importedFiles) {
          if (!existingIds.contains(f.id)) _files.add(f);
        }
        await _storage.saveFiles(_files);
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}
