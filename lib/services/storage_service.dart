import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/keypad_models.dart';
import '../models/note_models.dart';
import 'google_drive_service.dart';

class StorageSnapshot {
  final AppSettings settings;
  final List<KeypadPageConfig> keypads;
  final List<NoteFolder> folders;
  final List<SavedNoteFile> files;
  final List<DraftNote> drafts;
  final List<UserConstant> userConstants;
  final List<UserAction> userActions;
  final List<UserFunction> userFunctions;
  final List<UserDefinedList> userLists;
  final String currentNoteText;
  final String? currentFileId;
  final List<VoiceMemoAttachment> currentVoiceMemos;
  final Map<String, dynamic>? cachedRates;
  final String? ratesUpdatedIso;
  final DriveSyncMapping driveSyncMapping;

  const StorageSnapshot({
    required this.settings,
    required this.keypads,
    required this.folders,
    required this.files,
    required this.drafts,
    required this.userConstants,
    required this.userActions,
    required this.userFunctions,
    required this.userLists,
    required this.currentNoteText,
    this.currentFileId,
    this.currentVoiceMemos = const [],
    this.cachedRates,
    this.ratesUpdatedIso,
    this.driveSyncMapping = const DriveSyncMapping(),
  });
}

class StorageService {
  static const _kSettings = 'krishcalc_settings_v1';
  static const _kDecimalsMigrated2dpV3 = 'krishcalc_decimals_2dp_v3';
  static const _kCurrencyDefaultInrV4 = 'krishcalc_currency_inr_v4';
  static const _kKeypads = 'krishcalc_keypads_v1';
  static const _kKeypadsMigratedDeleteTopV2 = 'krishcalc_keypads_delete_top_v2';
  static const _kFolders = 'krishcalc_folders_v1';
  static const _kFiles = 'krishcalc_files_v1';
  static const _kDrafts = 'krishcalc_drafts_v1';
  static const _kConstants = 'krishcalc_constants_v1';
  static const _kActions = 'krishcalc_actions_v1';
  static const _kFunctions = 'krishcalc_functions_v1';
  static const _kUserLists = 'krishcalc_user_lists_v1';
  static const _kCurrentNote = 'krishcalc_current_note_v1';
  static const _kCurrentFileId = 'krishcalc_current_file_id_v1';
  static const _kCurrentVoiceMemos = 'krishcalc_current_voice_memos_v1';
  static const _kRates = 'krishcalc_currency_rates_v1';
  static const _kRatesDate = 'krishcalc_currency_updated_v1';
  static const _kDriveMapping = 'krishcalc_drive_mapping_v1';

  Future<StorageSnapshot> loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    AppSettings settings = const AppSettings();
    final settingsRaw = prefs.getString(_kSettings);
    if (settingsRaw != null) {
      try {
        settings = AppSettings.fromJson(
            json.decode(settingsRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
    if (!(prefs.getBool(_kDecimalsMigrated2dpV3) ?? false)) {
      await prefs.setBool(_kDecimalsMigrated2dpV3, true);
      if (settingsRaw != null && settings.decimalPlaces == 7) {
        settings = settings.copyWith(decimalPlaces: 2);
        await prefs.setString(_kSettings, json.encode(settings.toJson()));
      }
    }
    if (!(prefs.getBool(_kCurrencyDefaultInrV4) ?? false)) {
      await prefs.setBool(_kCurrencyDefaultInrV4, true);
      if (settingsRaw != null) {
        bool hasExplicitCurrency = false;
        try {
          final decoded = json.decode(settingsRaw) as Map<String, dynamic>;
          hasExplicitCurrency = decoded.containsKey('displayCurrencyCode');
        } catch (_) {}
        if (!hasExplicitCurrency &&
            settings.resultDisplayFormat == ResultDisplayFormat.commaDot) {
          settings = settings.copyWith(
            displayCurrencyCode: 'INR',
            resultDisplayFormat: ResultDisplayFormat.indianCommaDot,
          );
          await prefs.setString(_kSettings, json.encode(settings.toJson()));
        }
      }
    }

    List<KeypadPageConfig> keypads = KeypadActionCatalog.defaultKeypads();
    final keypadsRaw = prefs.getString(_kKeypads);
    if (keypadsRaw != null) {
      try {
        final list = json.decode(keypadsRaw) as List<dynamic>;
        if (list.isNotEmpty) {
          keypads = list
              .map((e) => KeypadPageConfig.fromJson(e as Map<String, dynamic>))
              .toList();
          if (!(prefs.getBool(_kKeypadsMigratedDeleteTopV2) ?? false)) {
            bool migratedAny = false;
            keypads = keypads.map((kp) {
              if ((kp.id == 'builtin_numeric' || kp.id == 'builtin_math') &&
                  kp.cells.length == 20 &&
                  kp.cells[3].main?.id == 'cmd_left' &&
                  kp.cells[4].main?.id == 'cmd_right' &&
                  kp.cells[18].main?.id == 'cmd_back' &&
                  kp.cells[19].main?.id == 'cmd_enter') {
                migratedAny = true;
                final updated = List<KeypadCell>.from(kp.cells);
                final prevLeft = updated[3];
                final prevRight = updated[4];
                updated[3] = updated[18];
                updated[4] = updated[19];
                updated[18] = prevLeft;
                updated[19] = prevRight;
                return kp.copyWith(cells: updated);
              }
              return kp;
            }).toList();
            await prefs.setBool(_kKeypadsMigratedDeleteTopV2, true);
            if (migratedAny) {
              await prefs.setString(
                _kKeypads,
                json.encode(keypads.map((e) => e.toJson()).toList()),
              );
            }
          }
        }
      } catch (_) {}
    } else {
      await prefs.setBool(_kKeypadsMigratedDeleteTopV2, true);
    }

    List<NoteFolder> folders = [];
    final foldersRaw = prefs.getString(_kFolders);
    if (foldersRaw != null) {
      try {
        folders = (json.decode(foldersRaw) as List<dynamic>)
            .map((e) => NoteFolder.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<SavedNoteFile> files = [];
    final filesRaw = prefs.getString(_kFiles);
    if (filesRaw != null) {
      try {
        files = (json.decode(filesRaw) as List<dynamic>)
            .map((e) => SavedNoteFile.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<DraftNote> drafts = [];
    final draftsRaw = prefs.getString(_kDrafts);
    if (draftsRaw != null) {
      try {
        drafts = (json.decode(draftsRaw) as List<dynamic>)
            .map((e) => DraftNote.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<UserConstant> constants = [];
    final constRaw = prefs.getString(_kConstants);
    if (constRaw != null) {
      try {
        constants = (json.decode(constRaw) as List<dynamic>)
            .map((e) => UserConstant.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<UserAction> actions = [];
    final actRaw = prefs.getString(_kActions);
    if (actRaw != null) {
      try {
        actions = (json.decode(actRaw) as List<dynamic>)
            .map((e) => UserAction.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<UserFunction> functions = [];
    final fnRaw = prefs.getString(_kFunctions);
    if (fnRaw != null) {
      try {
        functions = (json.decode(fnRaw) as List<dynamic>)
            .map((e) => UserFunction.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    List<UserDefinedList> userLists = _defaultUserLists();
    final ulRaw = prefs.getString(_kUserLists);
    if (ulRaw != null) {
      try {
        userLists = (json.decode(ulRaw) as List<dynamic>)
            .map((e) => UserDefinedList.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    final currentNote = prefs.getString(_kCurrentNote) ?? '';
    final currentFileId = prefs.getString(_kCurrentFileId);

    List<VoiceMemoAttachment> currentVoiceMemos = [];
    final currentMemosRaw = prefs.getString(_kCurrentVoiceMemos);
    if (currentMemosRaw != null) {
      try {
        currentVoiceMemos = (json.decode(currentMemosRaw) as List<dynamic>)
            .map((e) => VoiceMemoAttachment.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    Map<String, dynamic>? cachedRates;
    final ratesRaw = prefs.getString(_kRates);
    if (ratesRaw != null) {
      try {
        cachedRates = json.decode(ratesRaw) as Map<String, dynamic>;
      } catch (_) {}
    }
    final ratesDate = prefs.getString(_kRatesDate);

    DriveSyncMapping driveMapping = const DriveSyncMapping();
    final driveRaw = prefs.getString(_kDriveMapping);
    if (driveRaw != null) {
      try {
        driveMapping = DriveSyncMapping.fromJson(
            json.decode(driveRaw) as Map<String, dynamic>);
      } catch (_) {}
    }

    return StorageSnapshot(
      settings: settings,
      keypads: keypads,
      folders: folders,
      files: files,
      drafts: drafts,
      userConstants: constants,
      userActions: actions,
      userFunctions: functions,
      userLists: userLists,
      currentNoteText: currentNote,
      currentFileId: currentFileId,
      currentVoiceMemos: currentVoiceMemos,
      cachedRates: cachedRates,
      ratesUpdatedIso: ratesDate,
      driveSyncMapping: driveMapping,
    );
  }

  static List<UserDefinedList> _defaultUserLists() => [
        const UserDefinedList(
          id: 'default_tax_tips',
          name: 'Quick Tax & Tips',
          items: [
            UserListItem(label: 'Add 5% GST', value: ' + 5%'),
            UserListItem(label: 'Add 12% GST', value: ' + 12%'),
            UserListItem(label: 'Add 18% GST', value: ' + 18%'),
            UserListItem(label: '10% Discount', value: ' - 10%'),
            UserListItem(label: '15% Tip', value: ' + 15%'),
          ],
        ),
      ];

  Future<void> saveSettings(AppSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSettings, json.encode(s.toJson()));
  }

  Future<void> saveKeypads(List<KeypadPageConfig> k) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kKeypads, json.encode(k.map((e) => e.toJson()).toList()));
  }

  Future<void> saveFolders(List<NoteFolder> f) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kFolders, json.encode(f.map((e) => e.toJson()).toList()));
  }

  Future<void> saveFiles(List<SavedNoteFile> f) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kFiles, json.encode(f.map((e) => e.toJson()).toList()));
  }

  Future<void> saveDrafts(List<DraftNote> d) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kDrafts, json.encode(d.map((e) => e.toJson()).toList()));
  }

  Future<void> saveUserConstants(List<UserConstant> c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kConstants, json.encode(c.map((e) => e.toJson()).toList()));
  }

  Future<void> saveUserActions(List<UserAction> a) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kActions, json.encode(a.map((e) => e.toJson()).toList()));
  }

  Future<void> saveUserFunctions(List<UserFunction> f) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kFunctions, json.encode(f.map((e) => e.toJson()).toList()));
  }

  Future<void> saveUserLists(List<UserDefinedList> l) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kUserLists, json.encode(l.map((e) => e.toJson()).toList()));
  }

  Future<void> saveCurrentNote(String text, String? fileId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCurrentNote, text);
    if (fileId == null) {
      await prefs.remove(_kCurrentFileId);
    } else {
      await prefs.setString(_kCurrentFileId, fileId);
    }
  }

  Future<void> saveCurrentVoiceMemos(List<VoiceMemoAttachment> memos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _kCurrentVoiceMemos, json.encode(memos.map((e) => e.toJson()).toList()));
  }

  Future<void> saveRates(Map<String, double> rates, DateTime updated) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRates, json.encode(rates));
    await prefs.setString(_kRatesDate, updated.toIso8601String());
  }

  Future<void> saveDriveSyncMapping(DriveSyncMapping mapping) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDriveMapping, json.encode(mapping.toJson()));
  }
}
