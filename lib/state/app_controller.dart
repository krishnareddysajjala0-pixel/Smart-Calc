import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../engine/calc_engine.dart';
import '../engine/currency_converter.dart';
import '../models/app_settings.dart';
import '../models/keypad_models.dart';
import '../models/note_models.dart';
import '../models/note_templates.dart';
import '../services/floating_service.dart';
import '../services/google_drive_service.dart';
import '../services/storage_service.dart';
import '../services/voice_service.dart';

class UndoEntry {
  final String text;
  final TextSelection selection;
  const UndoEntry(this.text, this.selection);
}

class AppController extends ChangeNotifier {
  final StorageService _storage;
  final GoogleDriveBackupService _driveService;

  AppController({
    StorageService? storage,
    GoogleDriveBackupService? driveService,
  })  : _storage = storage ?? StorageService(),
        _driveService = driveService ??
            GoogleDriveBackupService(auth: GoogleSignInDriveAuthProvider());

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

  DriveSyncMapping _driveMapping = const DriveSyncMapping();
  DriveSyncMapping get driveMapping => _driveMapping;
  bool get isDriveConnected => (_driveMapping.accountEmail ?? '').isNotEmpty;
  bool _driveSyncing = false;
  bool get isDriveSyncing => _driveSyncing;
  bool _driveConnecting = false;
  bool get isDriveConnecting => _driveConnecting;
  bool _driveRestoring = false;
  bool get isDriveRestoring => _driveRestoring;
  String? _driveLastError;
  String? get driveLastError => _driveLastError;
  bool _driveNeedsReconnect = false;
  bool get driveNeedsReconnect => _driveNeedsReconnect;
  bool _driveConfigMissing = false;
  bool get driveConfigMissing => _driveConfigMissing;
  DriveBackupSummary? _driveRemoteSummary;
  DriveBackupSummary? get driveRemoteSummary => _driveRemoteSummary;
  bool _offerInitialDriveRestore = false;
  bool get shouldOfferInitialDriveRestore => _offerInitialDriveRestore;
  Timer? _autoDriveDebounce;
  bool _syncRequestedDuringRun = false;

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
    _driveMapping = snap.driveSyncMapping;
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

    _restoreDriveSessionSilently();
  }

  Future<void> _restoreDriveSessionSilently() async {
    try {
      if (!kIsWeb &&
          !isDriveConnected &&
          _driveService.auth is GoogleSignInDriveAuthProvider) {
        return;
      }
      final session = await _driveService.auth.restoreSession(
        customClientId: _settings.googleDriveCustomClientId,
      );
      if (session != null && session.email.isNotEmpty) {
        if (_driveMapping.accountEmail != session.email ||
            _driveMapping.accountDisplayName != session.displayName) {
          _driveMapping = _driveMapping.copyWith(
            accountEmail: session.email,
            accountDisplayName: session.displayName,
          );
          await _storage.saveDriveSyncMapping(_driveMapping);
          notifyListeners();
        }
        if (_files.isEmpty && _folders.isEmpty) {
          final summary = await checkRemoteDriveBackup(interactive: false);
          if (summary != null &&
              (summary.folderCount > 0 || summary.fileCount > 0)) {
            _offerInitialDriveRestore = true;
            notifyListeners();
          }
        }
      }
    } catch (_) {}
  }

  void _onVoiceServiceChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _autoDriveDebounce?.cancel();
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

  /// Clears the active sheet while pushing the previous text to Undo history.
  Future<void> clearCurrentSheet({bool clearVoiceMemos = false}) async {
    if (_currentText.isEmpty && (!clearVoiceMemos || _currentVoiceMemos.isEmpty)) {
      return;
    }
    if (_currentText.isNotEmpty) {
      _undoStack.add(
        UndoEntry(
          _currentText,
          TextSelection.collapsed(offset: _currentText.length),
        ),
      );
      if (_undoStack.length > 100) _undoStack.removeAt(0);
      _redoStack.clear();
      _currentText = '';
      recompute();
      await _storage.saveCurrentNote('', _currentFileId);
      FloatingWidgetServiceBridge.syncNoteText('');
    }
    if (clearVoiceMemos && _currentVoiceMemos.isNotEmpty) {
      _currentVoiceMemos = [];
      await _storage.saveCurrentVoiceMemos(const []);
      await voiceService.stopPlayback();
    }
    notifyListeners();
  }

  /// Opens a built-in template on a fresh sheet (saving any unsaved note as a Draft).
  Future<void> applyTemplate(NoteTemplate template) async {
    if (hasSaveableContent && _currentFileId == null) {
      await _addDraft(_currentText, voiceMemos: _currentVoiceMemos);
    }
    _undoStack.clear();
    _redoStack.clear();
    _currentFileId = null;
    _currentVoiceMemos = [];
    _currentText = template.content;
    recompute();
    FloatingWidgetServiceBridge.syncNoteText(_currentText);
    notifyListeners();
    await _storage.saveCurrentNote(_currentText, null);
    await _storage.saveCurrentVoiceMemos(const []);
    await voiceService.stopPlayback();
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
    _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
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
      _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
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
      _scheduleAutoDriveBackup();
      notifyListeners();
    }
  }

  Future<void> recoverDeletedFile(String id) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(isDeleted: false);
      await _storage.saveFiles(_files);
      _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> renameFile(String id, String newTitle) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(title: newTitle);
      await _storage.saveFiles(_files);
      _scheduleAutoDriveBackup();
      notifyListeners();
    }
  }

  Future<void> togglePinFile(String id) async {
    final idx = _files.indexWhere((f) => f.id == id);
    if (idx != -1) {
      _files[idx] = _files[idx].copyWith(isPinned: !_files[idx].isPinned);
      await _storage.saveFiles(_files);
      _scheduleAutoDriveBackup();
      notifyListeners();
    }
  }

  Future<SavedNoteFile> duplicateFile(SavedNoteFile source) async {
    final now = DateTime.now();
    final memosCopy = List<VoiceMemoAttachment>.from(source.voiceMemos);
    final copy = SavedNoteFile(
      id: '${now.microsecondsSinceEpoch}_dup',
      title: '${source.title} (Copy)',
      content: source.content,
      folderId: source.folderId,
      createdAt: now,
      updatedAt: now,
      isPinned: false,
      voiceMemos: memosCopy,
      history: [
        NoteVersion(
          id: '${now.microsecondsSinceEpoch}_dupv',
          savedAt: now,
          content: source.content,
          voiceMemos: memosCopy,
        ),
      ],
    );
    _files.add(copy);
    await _storage.saveFiles(_files);
    _scheduleAutoDriveBackup();
    notifyListeners();
    return copy;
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
    _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings next) async {
    _settings = next;
    recompute();
    notifyListeners();
    await _storage.saveSettings(next);
    _applyScreenTimeout();
    _scheduleAutoDriveBackup();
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
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> saveUserConstants(List<UserConstant> list) async {
    _userConstants = list;
    recompute();
    await _storage.saveUserConstants(list);
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> saveUserActions(List<UserAction> list) async {
    _userActions = list;
    await _storage.saveUserActions(list);
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> saveUserFunctions(List<UserFunction> list) async {
    _userFunctions = list;
    recompute();
    await _storage.saveUserFunctions(list);
    _scheduleAutoDriveBackup();
    notifyListeners();
  }

  Future<void> saveUserLists(List<UserDefinedList> list) async {
    _userLists = list;
    await _storage.saveUserLists(list);
    _scheduleAutoDriveBackup();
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

  // ---------------- Google Drive Folder Sync, Auto-Backup & Restore ----------------

  void dismissInitialDriveRestorePrompt() {
    if (_offerInitialDriveRestore) {
      _offerInitialDriveRestore = false;
      notifyListeners();
    }
  }

  void _scheduleAutoDriveBackup() {
    if (!_settings.googleDriveAutoBackup || !isDriveConnected) return;
    _autoDriveDebounce?.cancel();
    _autoDriveDebounce = Timer(const Duration(seconds: 4), () {
      syncToGoogleDriveNow(silent: true);
    });
  }

  Future<DriveAccountSession?> connectGoogleDrive() async {
    _driveConnecting = true;
    _driveLastError = null;
    _driveConfigMissing = false;
    _driveNeedsReconnect = false;
    notifyListeners();
    try {
      final session = await _driveService.auth.connectInteractive(
        customClientId: _settings.googleDriveCustomClientId,
      );
      _driveMapping = _driveMapping.copyWith(
        accountEmail: session.email,
        accountDisplayName: session.displayName,
      );
      await _storage.saveDriveSyncMapping(_driveMapping);

      if (!_settings.googleDriveAutoBackup) {
        _settings = _settings.copyWith(googleDriveAutoBackup: true);
        await _storage.saveSettings(_settings);
      }

      final remote = await checkRemoteDriveBackup(interactive: true);
      if (remote != null &&
          (remote.folderCount > 0 || remote.fileCount > 0)) {
        _offerInitialDriveRestore = _files.isEmpty && _folders.isEmpty;
      } else if (_folders.isNotEmpty || activeFiles.isNotEmpty) {
        await syncToGoogleDriveNow(interactive: true);
      }
      notifyListeners();
      return session;
    } on DriveAuthException catch (e) {
      if (!e.userCanceled) {
        _driveLastError = e.message;
        _driveConfigMissing = e.isConfigError;
        _driveNeedsReconnect = e.needsReconnect;
      }
      return null;
    } catch (e) {
      _driveLastError = 'Google Drive connection failed: $e';
      return null;
    } finally {
      _driveConnecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnectGoogleDrive() async {
    _autoDriveDebounce?.cancel();
    await _driveService.auth.disconnect();
    _driveMapping = _driveMapping.copyWith(clearSession: true);
    _driveRemoteSummary = null;
    _driveLastError = null;
    _driveNeedsReconnect = false;
    _driveConfigMissing = false;
    _offerInitialDriveRestore = false;
    await _storage.saveDriveSyncMapping(_driveMapping);
    if (_settings.googleDriveAutoBackup) {
      _settings = _settings.copyWith(googleDriveAutoBackup: false);
      await _storage.saveSettings(_settings);
    }
    notifyListeners();
  }

  Future<DriveBackupSummary?> checkRemoteDriveBackup({
    bool interactive = false,
  }) async {
    try {
      final summary = await _driveService.inspectRemoteBackup(
        knownMapping: _driveMapping,
        customClientId: _settings.googleDriveCustomClientId,
        interactive: interactive,
      );
      _driveRemoteSummary = summary;
      _driveLastError = null;
      _driveNeedsReconnect = false;
      notifyListeners();
      return summary;
    } on DriveAuthException catch (e) {
      _driveNeedsReconnect = e.needsReconnect;
      _driveConfigMissing = e.isConfigError;
      _driveLastError = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _driveLastError = 'Failed to inspect Drive backup: $e';
      notifyListeners();
      return null;
    }
  }

  Future<DriveSyncResult?> syncToGoogleDriveNow({
    bool interactive = false,
    bool silent = false,
  }) async {
    if (!isDriveConnected) {
      if (!silent) {
        _driveLastError = 'Connect a Google account first.';
        notifyListeners();
      }
      return null;
    }
    if (_driveSyncing) {
      _syncRequestedDuringRun = true;
      return null;
    }

    _driveSyncing = true;
    _syncRequestedDuringRun = false;
    _driveLastError = null;
    notifyListeners();

    try {
      final res = await _driveService.syncAll(
        currentMapping: _driveMapping,
        folders: _folders,
        files: _files,
        drafts: _drafts,
        userConstants: _userConstants,
        userActions: _userActions,
        userFunctions: _userFunctions,
        userLists: _userLists,
        settings: _settings,
        keypads: _keypads,
        formatReadableNote: (f) => exportSavedFileText(f),
        includeSettings: _settings.googleDriveIncludeSettings,
        interactive: interactive,
      );
      _driveMapping = res.mapping;
      _driveNeedsReconnect = false;
      _driveConfigMissing = false;
      _driveRemoteSummary = DriveBackupSummary(
        rootFolderId: res.mapping.rootFolderId ?? '',
        manifestFileId: res.mapping.manifestDriveId,
        folderCount: res.folderCount,
        fileCount: res.fileCount,
        draftCount: _drafts.length,
        voiceCount: res.voiceCount,
        hasSettings: _settings.googleDriveIncludeSettings,
        backedUpAt: res.syncedAt,
      );
      await _storage.saveDriveSyncMapping(_driveMapping);
      return res;
    } on DriveAuthException catch (e) {
      _driveNeedsReconnect = e.needsReconnect;
      _driveConfigMissing = e.isConfigError;
      _driveLastError = e.message;
      return null;
    } catch (e) {
      _driveLastError = 'Google Drive backup failed: $e';
      return null;
    } finally {
      _driveSyncing = false;
      notifyListeners();
      if (_syncRequestedDuringRun && _settings.googleDriveAutoBackup) {
        _syncRequestedDuringRun = false;
        _scheduleAutoDriveBackup();
      }
    }
  }

  Future<DriveRestorePayload?> restoreFromGoogleDrive({
    bool restoreSettings = true,
    bool replaceExisting = false,
    bool interactive = true,
  }) async {
    if (_driveRestoring) return null;
    _driveRestoring = true;
    _driveLastError = null;
    notifyListeners();

    try {
      final payload = await _driveService.restoreBackup(
        knownMapping: _driveMapping,
        customClientId: _settings.googleDriveCustomClientId,
        restoreSettings: restoreSettings,
        interactive: interactive,
      );

      if (replaceExisting) {
        _folders = List<NoteFolder>.from(payload.folders);
        _files = List<SavedNoteFile>.from(payload.files);
        _drafts = List<DraftNote>.from(payload.drafts);
        if (payload.userConstants.isNotEmpty) {
          _userConstants = List<UserConstant>.from(payload.userConstants);
        }
        if (payload.userActions.isNotEmpty) {
          _userActions = List<UserAction>.from(payload.userActions);
        }
        if (payload.userFunctions.isNotEmpty) {
          _userFunctions = List<UserFunction>.from(payload.userFunctions);
        }
        if (payload.userLists.isNotEmpty) {
          _userLists = List<UserDefinedList>.from(payload.userLists);
        }
      } else {
        final existingFolderIds = _folders.map((f) => f.id).toSet();
        for (final f in payload.folders) {
          if (!existingFolderIds.contains(f.id)) _folders.add(f);
        }
        final existingFileIds = _files.map((f) => f.id).toSet();
        for (final f in payload.files) {
          if (!existingFileIds.contains(f.id)) _files.add(f);
        }
        final existingDraftIds = _drafts.map((d) => d.id).toSet();
        for (final d in payload.drafts) {
          if (!existingDraftIds.contains(d.id)) _drafts.add(d);
        }
        final existingConstIds = _userConstants.map((c) => c.id).toSet();
        for (final c in payload.userConstants) {
          if (!existingConstIds.contains(c.id)) _userConstants.add(c);
        }
        final existingActIds = _userActions.map((a) => a.id).toSet();
        for (final a in payload.userActions) {
          if (!existingActIds.contains(a.id)) _userActions.add(a);
        }
        final existingFnIds = _userFunctions.map((f) => f.id).toSet();
        for (final f in payload.userFunctions) {
          if (!existingFnIds.contains(f.id)) _userFunctions.add(f);
        }
        final existingListIds = _userLists.map((l) => l.id).toSet();
        for (final l in payload.userLists) {
          if (!existingListIds.contains(l.id)) _userLists.add(l);
        }
      }

      if (restoreSettings && payload.settings != null) {
        _settings = payload.settings!.copyWith(
          googleDriveAutoBackup: _settings.googleDriveAutoBackup,
          googleDriveCustomClientId: _settings.googleDriveCustomClientId,
        );
        await _storage.saveSettings(_settings);
        _applyScreenTimeout();
      }
      if (restoreSettings &&
          payload.keypads != null &&
          payload.keypads!.isNotEmpty) {
        _keypads = List<KeypadPageConfig>.from(payload.keypads!);
        await _storage.saveKeypads(_keypads);
      }

      await _storage.saveFolders(_folders);
      await _storage.saveFiles(_files);
      await _storage.saveDrafts(_drafts);
      await _storage.saveUserConstants(_userConstants);
      await _storage.saveUserActions(_userActions);
      await _storage.saveUserFunctions(_userFunctions);
      await _storage.saveUserLists(_userLists);

      _driveMapping = payload.mapping;
      await _storage.saveDriveSyncMapping(_driveMapping);
      _offerInitialDriveRestore = false;
      _driveNeedsReconnect = false;
      recompute();
      return payload;
    } on DriveAuthException catch (e) {
      _driveNeedsReconnect = e.needsReconnect;
      _driveConfigMissing = e.isConfigError;
      _driveLastError = e.message;
      return null;
    } catch (e) {
      _driveLastError = 'Google Drive restore failed: $e';
      return null;
    } finally {
      _driveRestoring = false;
      notifyListeners();
    }
  }
}
