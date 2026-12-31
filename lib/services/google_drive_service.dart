import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../config/google_drive_config.dart';
import '../models/app_settings.dart';
import '../models/keypad_models.dart';
import '../models/note_models.dart';
import 'backup_file_io.dart';

class DriveAuthException implements Exception {
  final String message;
  final bool isConfigError;
  final bool userCanceled;
  final bool needsReconnect;

  const DriveAuthException(
    this.message, {
    this.isConfigError = false,
    this.userCanceled = false,
    this.needsReconnect = false,
  });

  @override
  String toString() => message;
}

class DriveAccountSession {
  final String email;
  final String? displayName;

  const DriveAccountSession({
    required this.email,
    this.displayName,
  });
}

class DriveSyncMapping {
  final String? rootFolderId;
  final String? manifestDriveId;
  final String? accountEmail;
  final String? accountDisplayName;
  final DateTime? lastBackupAt;
  final int lastFolderCount;
  final int lastFileCount;
  final int lastVoiceCount;
  final Map<String, String> folderDriveIds;
  final Map<String, String> fileDriveIds;
  final Map<String, String> memoDriveIds;

  const DriveSyncMapping({
    this.rootFolderId,
    this.manifestDriveId,
    this.accountEmail,
    this.accountDisplayName,
    this.lastBackupAt,
    this.lastFolderCount = 0,
    this.lastFileCount = 0,
    this.lastVoiceCount = 0,
    this.folderDriveIds = const {},
    this.fileDriveIds = const {},
    this.memoDriveIds = const {},
  });

  DriveSyncMapping copyWith({
    String? rootFolderId,
    String? manifestDriveId,
    String? accountEmail,
    String? accountDisplayName,
    DateTime? lastBackupAt,
    int? lastFolderCount,
    int? lastFileCount,
    int? lastVoiceCount,
    Map<String, String>? folderDriveIds,
    Map<String, String>? fileDriveIds,
    Map<String, String>? memoDriveIds,
    bool clearSession = false,
  }) =>
      DriveSyncMapping(
        rootFolderId: clearSession ? null : (rootFolderId ?? this.rootFolderId),
        manifestDriveId:
            clearSession ? null : (manifestDriveId ?? this.manifestDriveId),
        accountEmail: clearSession ? null : (accountEmail ?? this.accountEmail),
        accountDisplayName: clearSession
            ? null
            : (accountDisplayName ?? this.accountDisplayName),
        lastBackupAt: clearSession ? null : (lastBackupAt ?? this.lastBackupAt),
        lastFolderCount:
            clearSession ? 0 : (lastFolderCount ?? this.lastFolderCount),
        lastFileCount:
            clearSession ? 0 : (lastFileCount ?? this.lastFileCount),
        lastVoiceCount:
            clearSession ? 0 : (lastVoiceCount ?? this.lastVoiceCount),
        folderDriveIds:
            clearSession ? const {} : (folderDriveIds ?? this.folderDriveIds),
        fileDriveIds:
            clearSession ? const {} : (fileDriveIds ?? this.fileDriveIds),
        memoDriveIds:
            clearSession ? const {} : (memoDriveIds ?? this.memoDriveIds),
      );

  Map<String, dynamic> toJson() => {
        'rootFolderId': rootFolderId,
        'manifestDriveId': manifestDriveId,
        'accountEmail': accountEmail,
        'accountDisplayName': accountDisplayName,
        'lastBackupAt': lastBackupAt?.toIso8601String(),
        'lastFolderCount': lastFolderCount,
        'lastFileCount': lastFileCount,
        'lastVoiceCount': lastVoiceCount,
        'folderDriveIds': folderDriveIds,
        'fileDriveIds': fileDriveIds,
        'memoDriveIds': memoDriveIds,
      };

  factory DriveSyncMapping.fromJson(Map<String, dynamic> json) {
    Map<String, String> readMap(String key) {
      final raw = json[key];
      if (raw is! Map) return const {};
      return raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }

    return DriveSyncMapping(
      rootFolderId: json['rootFolderId'] as String?,
      manifestDriveId: json['manifestDriveId'] as String?,
      accountEmail: json['accountEmail'] as String?,
      accountDisplayName: json['accountDisplayName'] as String?,
      lastBackupAt: json['lastBackupAt'] != null
          ? DateTime.tryParse(json['lastBackupAt'] as String)
          : null,
      lastFolderCount: (json['lastFolderCount'] as num?)?.toInt() ?? 0,
      lastFileCount: (json['lastFileCount'] as num?)?.toInt() ?? 0,
      lastVoiceCount: (json['lastVoiceCount'] as num?)?.toInt() ?? 0,
      folderDriveIds: readMap('folderDriveIds'),
      fileDriveIds: readMap('fileDriveIds'),
      memoDriveIds: readMap('memoDriveIds'),
    );
  }
}

class DriveSyncResult {
  final int folderCount;
  final int fileCount;
  final int voiceCount;
  final DateTime syncedAt;
  final DriveSyncMapping mapping;

  const DriveSyncResult({
    required this.folderCount,
    required this.fileCount,
    required this.voiceCount,
    required this.syncedAt,
    required this.mapping,
  });
}

class DriveBackupSummary {
  final String rootFolderId;
  final String? manifestFileId;
  final int folderCount;
  final int fileCount;
  final int draftCount;
  final int voiceCount;
  final bool hasSettings;
  final DateTime? backedUpAt;

  const DriveBackupSummary({
    required this.rootFolderId,
    this.manifestFileId,
    required this.folderCount,
    required this.fileCount,
    required this.draftCount,
    required this.voiceCount,
    required this.hasSettings,
    this.backedUpAt,
  });
}

class DriveRestorePayload {
  final List<NoteFolder> folders;
  final List<SavedNoteFile> files;
  final List<DraftNote> drafts;
  final List<UserConstant> userConstants;
  final List<UserAction> userActions;
  final List<UserFunction> userFunctions;
  final List<UserDefinedList> userLists;
  final AppSettings? settings;
  final List<KeypadPageConfig>? keypads;
  final DriveSyncMapping mapping;
  final int restoredVoiceCount;

  const DriveRestorePayload({
    required this.folders,
    required this.files,
    required this.drafts,
    this.userConstants = const [],
    this.userActions = const [],
    this.userFunctions = const [],
    this.userLists = const [],
    this.settings,
    this.keypads,
    required this.mapping,
    this.restoredVoiceCount = 0,
  });
}

abstract class DriveAuthProvider {
  Future<DriveAccountSession?> restoreSession({String? customClientId});
  Future<DriveAccountSession> connectInteractive({String? customClientId});
  Future<String?> getAccessToken({
    bool interactive = false,
    String? customClientId,
  });
  Future<void> invalidateToken(String token);
  Future<void> disconnect();
}

/// Real Google Sign-In v7.x implementation supporting Android Credential
/// Manager + Google Identity Services on Web using `drive.file`.
class GoogleSignInDriveAuthProvider implements DriveAuthProvider {
  bool _initialized = false;
  String _initializedClientId = '';
  Future<void>? _initFuture;
  Future<void>? _restoreFuture;
  GoogleSignInAccount? _account;
  String? _cachedToken;
  DateTime? _cachedTokenAt;

  static const Duration _sdkInitTimeout = Duration(seconds: 12);
  static const Duration _interactiveAuthTimeout = Duration(seconds: 120);
  static const MethodChannel _platformChannel =
      MethodChannel('com.krish.calc/platform');

  Future<String?> _getAndroidSigningSha1() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final sha =
          await _platformChannel.invokeMethod<String>('getAppSigningSha1');
      final clean = sha?.trim() ?? '';
      return clean.isEmpty ? null : clean;
    } catch (_) {
      return null;
    }
  }

  Future<void> _ensureInitialized(String? customClientId) async {
    final clientId = GoogleDriveConfig.resolveWebClientId(customClientId);
    if (_initialized) return;
    if (kIsWeb && clientId.isEmpty) {
      throw const DriveAuthException(
        'Google Web OAuth Client ID is not configured yet.',
        isConfigError: true,
      );
    }
    var future = _initFuture;
    if (future == null) {
      future = GoogleSignIn.instance
          .initialize(
            clientId: kIsWeb ? clientId : null,
            serverClientId: (!kIsWeb && clientId.isNotEmpty) ? clientId : null,
          )
          .then((_) {
        _initialized = true;
        _initializedClientId = clientId;
      });
      _initFuture = future;
      future.then<void>(
        (_) {},
        onError: (_) {
          if (!kIsWeb && !_initialized && identical(_initFuture, future)) {
            _initFuture = null;
          }
        },
      );
    }
    try {
      await future.timeout(_sdkInitTimeout);
    } on TimeoutException {
      throw const DriveAuthException(
        'Google Sign-In service did not load in time. Check your internet connection or allow accounts.google.com and pop-ups, then try again.',
      );
    }
  }

  @override
  Future<DriveAccountSession?> restoreSession({String? customClientId}) async {
    final op = _restoreSessionImpl(customClientId: customClientId);
    _restoreFuture = op.then<void>((_) {}, onError: (_) {});
    return op;
  }

  Future<DriveAccountSession?> _restoreSessionImpl({
    String? customClientId,
  }) async {
    try {
      final clientId = GoogleDriveConfig.resolveWebClientId(customClientId);
      if (kIsWeb && clientId.isEmpty) return null;
      await _ensureInitialized(customClientId);
      if (GoogleSignIn.instance.supportsAuthenticate()) {
        try {
          final attempt =
              GoogleSignIn.instance.attemptLightweightAuthentication();
          final acc = attempt == null ? null : await attempt;
          if (acc != null) {
            _account = acc;
            return DriveAccountSession(
              email: acc.email,
              displayName: acc.displayName,
            );
          }
        } catch (_) {}
      }
      final silentAuthz = await GoogleSignIn.instance.authorizationClient
          .authorizationForScopes(const [GoogleDriveConfig.driveFileScope]);
      if (silentAuthz == null) return null;
      _cachedToken = silentAuthz.accessToken;
      _cachedTokenAt = DateTime.now();
      return await _fetchDriveProfile(silentAuthz.accessToken);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<DriveAccountSession> connectInteractive({
    String? customClientId,
  }) async {
    if (_restoreFuture != null) {
      try {
        await _restoreFuture;
      } catch (_) {}
    }
    final clientId = GoogleDriveConfig.resolveWebClientId(customClientId);
    if (_initialized &&
        clientId.isNotEmpty &&
        _initializedClientId != clientId) {
      throw const DriveAuthException(
        'Please restart the app to apply the updated OAuth Client ID.',
        isConfigError: true,
      );
    }
    var stage = 'initialization';
    try {
      await _ensureInitialized(customClientId);
      if (GoogleSignIn.instance.supportsAuthenticate()) {
        GoogleSignInAccount? acc;
        try {
          stage = 'account sign-in';
          acc = await GoogleSignIn.instance.authenticate(
            scopeHint: const [GoogleDriveConfig.driveFileScope],
          );
          _account = acc;
        } on GoogleSignInException catch (e) {
          if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
            rethrow;
          }
          // Fallback to direct Play Services scope authorization when
          // Credential Manager fails/cancels after account selection.
          stage = 'Google Drive authorization';
          final fallbackAuthz = await GoogleSignIn.instance.authorizationClient
              .authorizeScopes(const [GoogleDriveConfig.driveFileScope]);
          _cachedToken = fallbackAuthz.accessToken;
          _cachedTokenAt = DateTime.now();
          final profile = await _fetchDriveProfile(fallbackAuthz.accessToken);
          return profile ??
              const DriveAccountSession(
                email: 'Google Drive Connected',
              );
        }
        stage = 'Google Drive permission';
        final authz = await acc.authorizationClient.authorizationForScopes(
              const [GoogleDriveConfig.driveFileScope],
            ) ??
            await acc.authorizationClient.authorizeScopes(
              const [GoogleDriveConfig.driveFileScope],
            );
        _cachedToken = authz.accessToken;
        _cachedTokenAt = DateTime.now();
        return DriveAccountSession(
          email: acc.email,
          displayName: acc.displayName,
        );
      }

      // Web GIS flow separates authorization cleanly inside user tap.
      stage = 'Google Drive sign-in';
      final authz = await GoogleSignIn.instance.authorizationClient
          .authorizeScopes(const [GoogleDriveConfig.driveFileScope])
          .timeout(
        _interactiveAuthTimeout,
        onTimeout: () => throw const DriveAuthException(
          'Google Sign-In timed out waiting for confirmation. Allow pop-ups and try again.',
        ),
      );
      _cachedToken = authz.accessToken;
      _cachedTokenAt = DateTime.now();
      final profile = await _fetchDriveProfile(authz.accessToken);
      return profile ??
          const DriveAccountSession(
            email: 'Google Drive Connected',
          );
    } on GoogleSignInException catch (e) {
      throw await _toDriveAuthException(e, stage: stage);
    } catch (e) {
      if (e is DriveAuthException) rethrow;
      throw DriveAuthException('Unable to connect Google Drive ($stage): $e');
    }
  }

  /// Converts platform [GoogleSignInException]s into actionable [DriveAuthException]s
  /// with stage context and installed Android SHA-1 diagnostics.
  Future<DriveAuthException> _toDriveAuthException(
    GoogleSignInException e, {
    required String stage,
  }) async {
    final desc = (e.description ?? '').trim();
    final details = (e.details ?? '').toString().trim();
    final isAndroidNative =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (e.code == GoogleSignInExceptionCode.canceled ||
        e.code == GoogleSignInExceptionCode.interrupted) {
      if (isAndroidNative) {
        final sha1 = await _getAndroidSigningSha1();
        final reason = desc.isNotEmpty
            ? desc
            : (details.isNotEmpty ? details : e.code.name);
        final shaInfo = sha1 != null ? ' Installed SHA-1: $sha1.' : '';
        return DriveAuthException(
          'Google Sign-In did not complete during $stage ($reason). '
          'Verify SHA-1 matches Google Cloud and Google Drive permission is allowed.$shaInfo',
          userCanceled: false,
        );
      }
      return const DriveAuthException(
        'Google sign-in was canceled.',
        userCanceled: true,
      );
    }
    if (e.code == GoogleSignInExceptionCode.uiUnavailable) {
      return const DriveAuthException(
        'Google Sign-In popup could not open. Please allow pop-ups for this site and tap Connect Google Drive again.',
      );
    }
    final sha1 = isAndroidNative ? await _getAndroidSigningSha1() : null;
    final shaInfo = sha1 != null ? ' (Installed SHA-1: $sha1)' : '';
    if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
      return DriveAuthException(
        'Google OAuth Client ID setup issue during $stage (${desc.isNotEmpty ? desc : e.code.name})$shaInfo.',
        isConfigError: true,
      );
    }
    return DriveAuthException(
      'Google Sign-In failed during $stage: ${desc.isNotEmpty ? desc : e.code.name}$shaInfo',
    );
  }

  Future<DriveAccountSession?> _fetchDriveProfile(String token) async {
    try {
      final resp = await http.get(
        Uri.parse(
          'https://www.googleapis.com/drive/v3/about?fields=user(emailAddress,displayName)',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (resp.statusCode == 200) {
        final decoded = json.decode(resp.body) as Map<String, dynamic>;
        final user = decoded['user'] as Map<String, dynamic>?;
        final email = (user?['emailAddress'] as String? ?? '').trim();
        if (email.isNotEmpty) {
          return DriveAccountSession(
            email: email,
            displayName: user?['displayName'] as String?,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<String?> getAccessToken({
    bool interactive = false,
    String? customClientId,
  }) async {
    if (_cachedToken != null &&
        _cachedTokenAt != null &&
        DateTime.now().difference(_cachedTokenAt!).inMinutes < 45) {
      return _cachedToken;
    }

    final clientId = GoogleDriveConfig.resolveWebClientId(customClientId);
    if (kIsWeb && clientId.isEmpty) {
      if (interactive) {
        throw const DriveAuthException(
          'Google Web OAuth Client ID is not configured yet.',
          isConfigError: true,
        );
      }
      return null;
    }

    try {
      await _ensureInitialized(customClientId);
    } on DriveAuthException {
      if (interactive) rethrow;
      return null;
    }

    if (_restoreFuture != null) {
      try {
        await _restoreFuture;
      } catch (_) {}
    }

    var stage = 'Drive token refresh';
    try {
      if (GoogleSignIn.instance.supportsAuthenticate()) {
        if (_account == null) {
          try {
            final attempt =
                GoogleSignIn.instance.attemptLightweightAuthentication();
            _account = attempt == null ? null : await attempt;
          } catch (_) {}
        }
        if (_account == null && interactive) {
          try {
            stage = 'account sign-in';
            _account = await GoogleSignIn.instance.authenticate(
              scopeHint: const [GoogleDriveConfig.driveFileScope],
            );
          } on GoogleSignInException catch (e) {
            if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
              rethrow;
            }
          }
        }
        if (_account != null) {
          stage = 'Drive permission';
          var authz =
              await _account!.authorizationClient.authorizationForScopes(
            const [GoogleDriveConfig.driveFileScope],
          );
          if (authz == null && interactive) {
            authz = await _account!.authorizationClient.authorizeScopes(
              const [GoogleDriveConfig.driveFileScope],
            );
          }
          if (authz != null) {
            _cachedToken = authz.accessToken;
            _cachedTokenAt = DateTime.now();
            return _cachedToken;
          }
        }
      }

      stage = 'Google Drive authorization';
      var authz = await GoogleSignIn.instance.authorizationClient
          .authorizationForScopes(const [GoogleDriveConfig.driveFileScope]);
      if (authz == null && interactive) {
        authz = await GoogleSignIn.instance.authorizationClient
            .authorizeScopes(const [GoogleDriveConfig.driveFileScope]);
      }
      if (authz == null) return null;
      _cachedToken = authz.accessToken;
      _cachedTokenAt = DateTime.now();
      return _cachedToken;
    } on GoogleSignInException catch (e) {
      if (!interactive) return null;
      throw await _toDriveAuthException(e, stage: stage);
    }
  }

  @override
  Future<void> invalidateToken(String token) async {
    _cachedToken = null;
    _cachedTokenAt = null;
    try {
      await _account?.authorizationClient
          .clearAuthorizationToken(accessToken: token);
    } catch (_) {}
    try {
      await GoogleSignIn.instance.authorizationClient
          .clearAuthorizationToken(accessToken: token);
    } catch (_) {}
  }

  @override
  Future<void> disconnect() async {
    _cachedToken = null;
    _cachedTokenAt = null;
    _account = null;
    try {
      if (_initialized) {
        await GoogleSignIn.instance.disconnect();
      }
    } catch (_) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
  }
}

typedef VoiceBytesReader = Future<Uint8List?> Function(String filePath);
typedef VoiceBytesWriter = Future<String?> Function({
  required String memoId,
  required Uint8List bytes,
  required String extension,
});

/// Handles mirrored folder creation, incremental auto-backup, and full restore
/// using Google Drive REST v3 + `drive.file`.
class GoogleDriveBackupService {
  static const _filesBase = 'https://www.googleapis.com/drive/v3/files';
  static const _uploadBase = 'https://www.googleapis.com/upload/drive/v3/files';
  static const _folderMime = 'application/vnd.google-apps.folder';

  final DriveAuthProvider auth;
  final http.Client _http;
  final VoiceBytesReader _readVoiceBytes;
  final VoiceBytesWriter _writeVoiceBytes;

  GoogleDriveBackupService({
    required this.auth,
    http.Client? httpClient,
    VoiceBytesReader? readVoiceBytes,
    VoiceBytesWriter? writeVoiceBytes,
  })  : _http = httpClient ?? http.Client(),
        _readVoiceBytes = readVoiceBytes ?? BackupFileIo.readVoiceBytes,
        _writeVoiceBytes = writeVoiceBytes ?? BackupFileIo.writeVoiceBytes;

  static String _escapeQuery(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

  static String _safeDriveName(String raw, {String fallback = 'Note'}) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return fallback;
    return cleaned.length > 96 ? cleaned.substring(0, 96).trim() : cleaned;
  }

  static String _guessAudioExtension(String pathOrDataUrl) {
    final lower = pathOrDataUrl.toLowerCase();
    if (lower.contains('audio/mp4') || lower.endsWith('.m4a')) return 'm4a';
    if (lower.contains('audio/wav') || lower.endsWith('.wav')) return 'wav';
    if (lower.contains('audio/ogg') || lower.endsWith('.ogg')) return 'ogg';
    if (lower.contains('audio/webm') || lower.endsWith('.webm')) return 'webm';
    return 'm4a';
  }

  static String _mimeForAudioExt(String ext) {
    switch (ext.toLowerCase()) {
      case 'm4a':
        return 'audio/mp4';
      case 'wav':
        return 'audio/wav';
      case 'ogg':
        return 'audio/ogg';
      default:
        return 'audio/webm';
    }
  }

  Future<http.Response> _sendAuthed(
    Future<http.Response> Function(String token) requestFn, {
    required bool interactive,
    String? customClientId,
  }) async {
    var token = await auth.getAccessToken(
      interactive: interactive,
      customClientId: customClientId,
    );
    if (token == null || token.isEmpty) {
      throw const DriveAuthException(
        'Google Drive session expired. Please reconnect.',
        needsReconnect: true,
      );
    }

    var resp = await requestFn(token);
    if (resp.statusCode == 401) {
      await auth.invalidateToken(token);
      token = await auth.getAccessToken(
        interactive: interactive,
        customClientId: customClientId,
      );
      if (token == null || token.isEmpty) {
        throw const DriveAuthException(
          'Google Drive session expired. Please reconnect.',
          needsReconnect: true,
        );
      }
      resp = await requestFn(token);
    }
    if (resp.statusCode == 401 || resp.statusCode == 403) {
      throw DriveAuthException(
        'Google Drive authorization denied (${resp.statusCode}). Please reconnect.',
        needsReconnect: true,
      );
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Google Drive error ${resp.statusCode}: ${resp.body}');
    }
    return resp;
  }

  Future<Map<String, dynamic>?> _getFileMeta(
    String fileId, {
    required bool interactive,
    String? customClientId,
  }) async {
    try {
      final resp = await _sendAuthed(
        (token) => _http.get(
          Uri.parse(
            '$_filesBase/$fileId?fields=id,name,mimeType,parents,trashed,appProperties,modifiedTime',
          ),
          headers: {'Authorization': 'Bearer $token'},
        ),
        interactive: interactive,
        customClientId: customClientId,
      );
      final map = json.decode(resp.body) as Map<String, dynamic>;
      if (map['trashed'] == true) return null;
      return map;
    } catch (e) {
      if (e is DriveAuthException) rethrow;
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _queryFiles(
    String q, {
    required bool interactive,
    String? customClientId,
  }) async {
    final results = <Map<String, dynamic>>[];
    String? pageToken;
    do {
      final params = <String, String>{
        'q': q,
        'spaces': 'drive',
        'pageSize': '100',
        'fields':
            'nextPageToken,files(id,name,mimeType,parents,trashed,appProperties,modifiedTime)',
      };
      if (pageToken != null) params['pageToken'] = pageToken;
      final uri = Uri.parse(_filesBase).replace(queryParameters: params);
      final resp = await _sendAuthed(
        (token) => _http.get(uri, headers: {'Authorization': 'Bearer $token'}),
        interactive: interactive,
        customClientId: customClientId,
      );
      final decoded = json.decode(resp.body) as Map<String, dynamic>;
      final list = decoded['files'] as List<dynamic>? ?? const [];
      for (final item in list) {
        if (item is Map<String, dynamic> && item['trashed'] != true) {
          results.add(item);
        }
      }
      pageToken = decoded['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);
    return results;
  }

  Future<String> _ensureRootFolder(
    DriveSyncMapping mapping, {
    required bool interactive,
    String? customClientId,
  }) async {
    if (mapping.rootFolderId != null) {
      final meta = await _getFileMeta(
        mapping.rootFolderId!,
        interactive: interactive,
        customClientId: customClientId,
      );
      if (meta != null && meta['mimeType'] == _folderMime) {
        return mapping.rootFolderId!;
      }
    }

    final existing = await _queryFiles(
      "name = '${_escapeQuery(GoogleDriveConfig.backupRootFolderName)}' and mimeType = '$_folderMime' and trashed = false",
      interactive: interactive,
      customClientId: customClientId,
    );
    if (existing.isNotEmpty) {
      return existing.first['id'] as String;
    }

    final resp = await _sendAuthed(
      (token) => _http.post(
        Uri.parse('$_filesBase?fields=id,name'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: json.encode({
          'name': GoogleDriveConfig.backupRootFolderName,
          'mimeType': _folderMime,
          'appProperties': {'smartCalcRoot': 'true'},
        }),
      ),
      interactive: interactive,
      customClientId: customClientId,
    );
    final created = json.decode(resp.body) as Map<String, dynamic>;
    return created['id'] as String;
  }

  Future<String> _ensureChildFolder({
    required NoteFolder folder,
    required String targetParentId,
    String? knownDriveId,
    required bool interactive,
    String? customClientId,
  }) async {
    final safeName = _safeDriveName(folder.name, fallback: 'Folder');
    Map<String, dynamic>? existing;

    if (knownDriveId != null) {
      existing = await _getFileMeta(
        knownDriveId,
        interactive: interactive,
        customClientId: customClientId,
      );
    }
    if (existing == null) {
      final byProp = await _queryFiles(
        "mimeType = '$_folderMime' and trashed = false and appProperties has { key='smartCalcFolderId' and value='${_escapeQuery(folder.id)}' }",
        interactive: interactive,
        customClientId: customClientId,
      );
      if (byProp.isNotEmpty) {
        existing = byProp.first;
      }
    }
    if (existing == null) {
      final byName = await _queryFiles(
        "'${_escapeQuery(targetParentId)}' in parents and name = '${_escapeQuery(safeName)}' and mimeType = '$_folderMime' and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      if (byName.isNotEmpty) {
        existing = byName.first;
      }
    }

    if (existing != null) {
      final existingId = existing['id'] as String;
      final curParents = (existing['parents'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      final curName = existing['name'] as String? ?? '';
      final needsRename = curName != safeName;
      final needsMove = !curParents.contains(targetParentId);
      if (needsRename || needsMove) {
        final params = <String, String>{'fields': 'id,name,parents'};
        if (needsMove) {
          params['addParents'] = targetParentId;
          final remove = curParents.where((p) => p != targetParentId).join(',');
          if (remove.isNotEmpty) params['removeParents'] = remove;
        }
        await _sendAuthed(
          (token) => _http.patch(
            Uri.parse('$_filesBase/$existingId').replace(queryParameters: params),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: json.encode({
              if (needsRename) 'name': safeName,
              'appProperties': {'smartCalcFolderId': folder.id},
            }),
          ),
          interactive: interactive,
          customClientId: customClientId,
        );
      }
      return existingId;
    }

    final resp = await _sendAuthed(
      (token) => _http.post(
        Uri.parse('$_filesBase?fields=id,name'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: json.encode({
          'name': safeName,
          'mimeType': _folderMime,
          'parents': [targetParentId],
          'appProperties': {'smartCalcFolderId': folder.id},
        }),
      ),
      interactive: interactive,
      customClientId: customClientId,
    );
    final created = json.decode(resp.body) as Map<String, dynamic>;
    return created['id'] as String;
  }

  Future<String> _uploadOrUpdateMultipart({
    String? knownDriveId,
    String? lookupAppPropKey,
    String? lookupAppPropValue,
    required String name,
    required String parentId,
    required String mimeType,
    required Uint8List bytes,
    required Map<String, String> appProperties,
    required bool interactive,
    String? customClientId,
  }) async {
    Map<String, dynamic>? existing;
    if (knownDriveId != null) {
      existing = await _getFileMeta(
        knownDriveId,
        interactive: interactive,
        customClientId: customClientId,
      );
    }
    if (existing == null &&
        lookupAppPropKey != null &&
        lookupAppPropValue != null) {
      final found = await _queryFiles(
        "trashed = false and appProperties has { key='${_escapeQuery(lookupAppPropKey)}' and value='${_escapeQuery(lookupAppPropValue)}' }",
        interactive: interactive,
        customClientId: customClientId,
      );
      if (found.isNotEmpty) existing = found.first;
    }
    if (existing == null) {
      final byName = await _queryFiles(
        "'${_escapeQuery(parentId)}' in parents and name = '${_escapeQuery(name)}' and mimeType != '$_folderMime' and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      for (final candidate in byName) {
        final props = candidate['appProperties'] as Map? ?? const {};
        final ownerProp = lookupAppPropKey == null
            ? null
            : props[lookupAppPropKey]?.toString();
        if (ownerProp == null || ownerProp == lookupAppPropValue) {
          existing = candidate;
          break;
        }
      }
    }

    final existingId = existing?['id'] as String?;
    final existingParents = (existing?['parents'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();

    final metadata = <String, dynamic>{
      'name': name,
      'appProperties': appProperties,
      if (existingId == null) 'parents': [parentId],
    };

    final boundary = 'smartcalc_drive_${DateTime.now().microsecondsSinceEpoch}';
    final bodyBuilder = BytesBuilder(copy: false)
      ..add(utf8.encode(
          '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n'))
      ..add(utf8.encode(json.encode(metadata)))
      ..add(utf8.encode('\r\n--$boundary\r\nContent-Type: $mimeType\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));
    final bodyBytes = bodyBuilder.takeBytes();

    final queryParams = <String, String>{
      'uploadType': 'multipart',
      'fields': 'id,name,parents',
    };
    if (existingId != null && !existingParents.contains(parentId)) {
      queryParams['addParents'] = parentId;
      final remove = existingParents.where((p) => p != parentId).join(',');
      if (remove.isNotEmpty) queryParams['removeParents'] = remove;
    }

    final uri = Uri.parse(
      existingId == null ? _uploadBase : '$_uploadBase/$existingId',
    ).replace(queryParameters: queryParams);

    final resp = await _sendAuthed(
      (token) => existingId == null
          ? _http.post(
              uri,
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'multipart/related; boundary=$boundary',
              },
              body: bodyBytes,
            )
          : _http.patch(
              uri,
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'multipart/related; boundary=$boundary',
              },
              body: bodyBytes,
            ),
      interactive: interactive,
      customClientId: customClientId,
    );
    final decoded = json.decode(resp.body) as Map<String, dynamic>;
    return decoded['id'] as String;
  }

  Future<void> _trashDriveFile(
    String fileId, {
    required bool interactive,
    String? customClientId,
  }) async {
    try {
      await _sendAuthed(
        (token) => _http.patch(
          Uri.parse('$_filesBase/$fileId'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: json.encode({'trashed': true}),
        ),
        interactive: interactive,
        customClientId: customClientId,
      );
    } catch (e) {
      if (e is DriveAuthException) rethrow;
    }
  }

  Future<Uint8List> _downloadFileBytes(
    String fileId, {
    required bool interactive,
    String? customClientId,
  }) async {
    final resp = await _sendAuthed(
      (token) => _http.get(
        Uri.parse('$_filesBase/$fileId?alt=media'),
        headers: {'Authorization': 'Bearer $token'},
      ),
      interactive: interactive,
      customClientId: customClientId,
    );
    return resp.bodyBytes;
  }

  /// Syncs all folders, active saved notes (readable `.txt`), voice audio
  /// attachments, and full lossless manifest into `Smart Calc Backup`.
  Future<DriveSyncResult> syncAll({
    required DriveSyncMapping currentMapping,
    required List<NoteFolder> folders,
    required List<SavedNoteFile> files,
    required List<DraftNote> drafts,
    required List<UserConstant> userConstants,
    required List<UserAction> userActions,
    required List<UserFunction> userFunctions,
    required List<UserDefinedList> userLists,
    required AppSettings settings,
    required List<KeypadPageConfig> keypads,
    required String Function(SavedNoteFile file) formatReadableNote,
    bool includeSettings = true,
    bool interactive = false,
  }) async {
    final customClientId = settings.googleDriveCustomClientId;
    final rootId = await _ensureRootFolder(
      currentMapping,
      interactive: interactive,
      customClientId: customClientId,
    );

    // 1. Sync folders in topological (parent-first) order so nested folders match.
    final nextFolderIds = <String, String>{};
    final folderById = {for (final f in folders) f.id: f};
    final remaining = List<NoteFolder>.from(folders);

    while (remaining.isNotEmpty) {
      var progressed = false;
      for (int i = 0; i < remaining.length; i++) {
        final f = remaining[i];
        final pId = f.parentId;
        if (pId == null || !folderById.containsKey(pId)) {
          final driveId = await _ensureChildFolder(
            folder: f,
            targetParentId: rootId,
            knownDriveId: currentMapping.folderDriveIds[f.id],
            interactive: interactive,
            customClientId: customClientId,
          );
          nextFolderIds[f.id] = driveId;
          remaining.removeAt(i);
          progressed = true;
          break;
        }
        final parentDriveId = nextFolderIds[pId];
        if (parentDriveId != null) {
          final driveId = await _ensureChildFolder(
            folder: f,
            targetParentId: parentDriveId,
            knownDriveId: currentMapping.folderDriveIds[f.id],
            interactive: interactive,
            customClientId: customClientId,
          );
          nextFolderIds[f.id] = driveId;
          remaining.removeAt(i);
          progressed = true;
          break;
        }
      }
      if (!progressed) {
        // Fallback for any malformed/cyclic parent reference.
        final f = remaining.removeAt(0);
        final driveId = await _ensureChildFolder(
          folder: f,
          targetParentId: rootId,
          knownDriveId: currentMapping.folderDriveIds[f.id],
          interactive: interactive,
          customClientId: customClientId,
        );
        nextFolderIds[f.id] = driveId;
      }
    }

    // Trash deleted local folders from Drive.
    for (final old in currentMapping.folderDriveIds.entries) {
      if (!nextFolderIds.containsKey(old.key)) {
        await _trashDriveFile(
          old.value,
          interactive: interactive,
          customClientId: customClientId,
        );
      }
    }

    // 2. Sync active saved files as readable `.txt` inside their matching folder.
    final nextFileIds = <String, String>{};
    final activeFiles = files.where((f) => !f.isDeleted).toList();
    for (final file in activeFiles) {
      final parentId = nextFolderIds[file.folderId] ?? rootId;
      final txtName = '${_safeDriveName(file.title, fallback: 'Note')}.txt';
      final contentStr = formatReadableNote(file);
      final driveId = await _uploadOrUpdateMultipart(
        knownDriveId: currentMapping.fileDriveIds[file.id],
        lookupAppPropKey: 'smartCalcFileId',
        lookupAppPropValue: file.id,
        name: txtName,
        parentId: parentId,
        mimeType: 'text/plain; charset=UTF-8',
        bytes: Uint8List.fromList(utf8.encode(contentStr)),
        appProperties: {'smartCalcFileId': file.id},
        interactive: interactive,
        customClientId: customClientId,
      );
      nextFileIds[file.id] = driveId;
    }

    // Trash deleted/purged saved `.txt` files from Drive.
    for (final old in currentMapping.fileDriveIds.entries) {
      if (!nextFileIds.containsKey(old.key)) {
        await _trashDriveFile(
          old.value,
          interactive: interactive,
          customClientId: customClientId,
        );
      }
    }

    // 3. Sync voice memo audio binaries into each note's matching Drive folder.
    final nextMemoIds = <String, String>{};
    final memoExtensions = <String, String>{};
    final seenMemoIds = <String>{};

    Future<void> syncMemo(VoiceMemoAttachment memo, String parentDriveId) async {
      if (!seenMemoIds.add(memo.id)) return;
      final ext = _guessAudioExtension(memo.filePath);
      memoExtensions[memo.id] = ext;

      final existingId = currentMapping.memoDriveIds[memo.id];
      if (existingId != null) {
        final meta = await _getFileMeta(
          existingId,
          interactive: interactive,
          customClientId: customClientId,
        );
        if (meta != null) {
          nextMemoIds[memo.id] = existingId;
          return;
        }
      }

      final bytes = await _readVoiceBytes(memo.filePath);
      if (bytes == null || bytes.isEmpty) return;

      final memoName =
          '${_safeDriveName(memo.title, fallback: 'Voice')}_${memo.id}.$ext';
      final driveId = await _uploadOrUpdateMultipart(
        lookupAppPropKey: 'smartCalcMemoId',
        lookupAppPropValue: memo.id,
        name: memoName,
        parentId: parentDriveId,
        mimeType: _mimeForAudioExt(ext),
        bytes: bytes,
        appProperties: {'smartCalcMemoId': memo.id},
        interactive: interactive,
        customClientId: customClientId,
      );
      nextMemoIds[memo.id] = driveId;
    }

    for (final file in activeFiles) {
      final parentId = nextFolderIds[file.folderId] ?? rootId;
      for (final memo in file.voiceMemos) {
        await syncMemo(memo, parentId);
      }
      for (final v in file.history) {
        for (final memo in v.voiceMemos) {
          await syncMemo(memo, parentId);
        }
      }
    }
    for (final draft in drafts) {
      for (final memo in draft.voiceMemos) {
        await syncMemo(memo, rootId);
      }
    }

    // 4. Upload lossless backup manifest JSON (`smart_calc_manifest.json`) at root.
    final now = DateTime.now();
    final manifestJson = <String, dynamic>{
      'type': 'krishcalc_google_drive_backup',
      'version': 2,
      'backedUpAt': now.toIso8601String(),
      'folders': folders.map((f) => f.toJson()).toList(),
      'files': files.map((f) => f.toJson()).toList(),
      'drafts': drafts.map((d) => d.toJson()).toList(),
      'userConstants': userConstants.map((c) => c.toJson()).toList(),
      'userActions': userActions.map((a) => a.toJson()).toList(),
      'userFunctions': userFunctions.map((f) => f.toJson()).toList(),
      'userLists': userLists.map((l) => l.toJson()).toList(),
      'voiceMemoDriveIds': nextMemoIds,
      'voiceMemoExtensions': memoExtensions,
      if (includeSettings) ...{
        'settings': settings.toJson(),
        'keypads': keypads.map((k) => k.toJson()).toList(),
      },
    };

    final manifestId = await _uploadOrUpdateMultipart(
      knownDriveId: currentMapping.manifestDriveId,
      lookupAppPropKey: 'smartCalcManifest',
      lookupAppPropValue: 'true',
      name: GoogleDriveConfig.manifestFileName,
      parentId: rootId,
      mimeType: 'application/json; charset=UTF-8',
      bytes: Uint8List.fromList(utf8.encode(json.encode(manifestJson))),
      appProperties: {'smartCalcManifest': 'true'},
      interactive: interactive,
      customClientId: customClientId,
    );

    final nextMapping = currentMapping.copyWith(
      rootFolderId: rootId,
      manifestDriveId: manifestId,
      lastBackupAt: now,
      lastFolderCount: folders.length,
      lastFileCount: activeFiles.length,
      lastVoiceCount: nextMemoIds.length,
      folderDriveIds: nextFolderIds,
      fileDriveIds: nextFileIds,
      memoDriveIds: nextMemoIds,
    );

    return DriveSyncResult(
      folderCount: folders.length,
      fileCount: activeFiles.length,
      voiceCount: nextMemoIds.length,
      syncedAt: now,
      mapping: nextMapping,
    );
  }

  Future<DriveBackupSummary?> inspectRemoteBackup({
    DriveSyncMapping? knownMapping,
    String? customClientId,
    bool interactive = false,
  }) async {
    String? rootId = knownMapping?.rootFolderId;
    if (rootId != null) {
      final meta = await _getFileMeta(
        rootId,
        interactive: interactive,
        customClientId: customClientId,
      );
      if (meta == null) rootId = null;
    }
    if (rootId == null) {
      final roots = await _queryFiles(
        "name = '${_escapeQuery(GoogleDriveConfig.backupRootFolderName)}' and mimeType = '$_folderMime' and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      if (roots.isEmpty) return null;
      rootId = roots.first['id'] as String;
    }

    final manifests = await _queryFiles(
      "'${_escapeQuery(rootId)}' in parents and name = '${_escapeQuery(GoogleDriveConfig.manifestFileName)}' and trashed = false",
      interactive: interactive,
      customClientId: customClientId,
    );
    if (manifests.isEmpty) {
      final folders = await _queryFiles(
        "'${_escapeQuery(rootId)}' in parents and mimeType = '$_folderMime' and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      final files = await _queryFiles(
        "'${_escapeQuery(rootId)}' in parents and mimeType != '$_folderMime' and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      if (folders.isEmpty && files.isEmpty) return null;
      return DriveBackupSummary(
        rootFolderId: rootId,
        folderCount: folders.length,
        fileCount: files.length,
        draftCount: 0,
        voiceCount: 0,
        hasSettings: false,
      );
    }

    final mId = manifests.first['id'] as String;
    final bytes = await _downloadFileBytes(
      mId,
      interactive: interactive,
      customClientId: customClientId,
    );
    final decoded = json.decode(utf8.decode(bytes)) as Map<String, dynamic>;
    final folders = decoded['folders'] as List<dynamic>? ?? const [];
    final files = (decoded['files'] as List<dynamic>? ?? const [])
        .where((e) => e is Map && e['isDeleted'] != true)
        .toList();
    final drafts = decoded['drafts'] as List<dynamic>? ?? const [];
    final voiceMap = decoded['voiceMemoDriveIds'] as Map? ?? const {};

    return DriveBackupSummary(
      rootFolderId: rootId,
      manifestFileId: mId,
      folderCount: folders.length,
      fileCount: files.length,
      draftCount: drafts.length,
      voiceCount: voiceMap.length,
      hasSettings: decoded['settings'] is Map,
      backedUpAt: decoded['backedUpAt'] != null
          ? DateTime.tryParse(decoded['backedUpAt'] as String)
          : null,
    );
  }

  /// Restores folders, notes, drafts, extensions, settings, and voice audio
  /// files from `Smart Calc Backup` in Google Drive.
  Future<DriveRestorePayload> restoreBackup({
    DriveSyncMapping? knownMapping,
    String? customClientId,
    bool restoreSettings = true,
    bool interactive = true,
  }) async {
    final roots = await _queryFiles(
      "name = '${_escapeQuery(GoogleDriveConfig.backupRootFolderName)}' and mimeType = '$_folderMime' and trashed = false",
      interactive: interactive,
      customClientId: customClientId,
    );
    if (roots.isEmpty) {
      throw const DriveAuthException(
        'No "Smart Calc Backup" folder found in this Google Drive account.',
      );
    }
    final rootId = roots.first['id'] as String;

    final manifests = await _queryFiles(
      "'${_escapeQuery(rootId)}' in parents and name = '${_escapeQuery(GoogleDriveConfig.manifestFileName)}' and trashed = false",
      interactive: interactive,
      customClientId: customClientId,
    );

    if (manifests.isEmpty) {
      return _restoreFromRawDriveTree(
        rootId: rootId,
        knownMapping: knownMapping,
        interactive: interactive,
        customClientId: customClientId,
      );
    }

    final manifestId = manifests.first['id'] as String;
    final bytes = await _downloadFileBytes(
      manifestId,
      interactive: interactive,
      customClientId: customClientId,
    );
    final map = json.decode(utf8.decode(bytes)) as Map<String, dynamic>;

    final folders = (map['folders'] as List<dynamic>? ?? const [])
        .map((e) => NoteFolder.fromJson(e as Map<String, dynamic>))
        .toList();
    final rawFiles = (map['files'] as List<dynamic>? ?? const [])
        .map((e) => SavedNoteFile.fromJson(e as Map<String, dynamic>))
        .toList();
    final rawDrafts = (map['drafts'] as List<dynamic>? ?? const [])
        .map((e) => DraftNote.fromJson(e as Map<String, dynamic>))
        .toList();

    final constants = (map['userConstants'] as List<dynamic>? ?? const [])
        .map((e) => UserConstant.fromJson(e as Map<String, dynamic>))
        .toList();
    final actions = (map['userActions'] as List<dynamic>? ?? const [])
        .map((e) => UserAction.fromJson(e as Map<String, dynamic>))
        .toList();
    final functions = (map['userFunctions'] as List<dynamic>? ?? const [])
        .map((e) => UserFunction.fromJson(e as Map<String, dynamic>))
        .toList();
    final userLists = (map['userLists'] as List<dynamic>? ?? const [])
        .map((e) => UserDefinedList.fromJson(e as Map<String, dynamic>))
        .toList();

    final memoDriveIds = (map['voiceMemoDriveIds'] as Map? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));
    final memoExts = (map['voiceMemoExtensions'] as Map? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));

    final restoredMemoPaths = <String, String>{};
    for (final entry in memoDriveIds.entries) {
      try {
        final audioBytes = await _downloadFileBytes(
          entry.value,
          interactive: interactive,
          customClientId: customClientId,
        );
        final writtenPath = await _writeVoiceBytes(
          memoId: entry.key,
          bytes: audioBytes,
          extension: memoExts[entry.key] ?? 'm4a',
        );
        if (writtenPath != null && writtenPath.isNotEmpty) {
          restoredMemoPaths[entry.key] = writtenPath;
        }
      } catch (e) {
        if (e is DriveAuthException) rethrow;
      }
    }

    List<VoiceMemoAttachment> remapMemos(List<VoiceMemoAttachment> list) {
      return list
          .map((m) => restoredMemoPaths.containsKey(m.id)
              ? m.copyWith(filePath: restoredMemoPaths[m.id])
              : m)
          .toList();
    }

    final files = rawFiles
        .map((f) => f.copyWith(
              voiceMemos: remapMemos(f.voiceMemos),
              history: f.history
                  .map((v) => NoteVersion(
                        id: v.id,
                        savedAt: v.savedAt,
                        content: v.content,
                        voiceMemos: remapMemos(v.voiceMemos),
                      ))
                  .toList(),
            ))
        .toList();

    final drafts = rawDrafts
        .map((d) => DraftNote(
              id: d.id,
              content: d.content,
              updatedAt: d.updatedAt,
              voiceMemos: remapMemos(d.voiceMemos),
            ))
        .toList();

    final restoredSettings = restoreSettings && map['settings'] is Map
        ? AppSettings.fromJson((map['settings'] as Map).cast<String, dynamic>())
        : null;
    final restoredKeypads = restoreSettings && map['keypads'] is List
        ? (map['keypads'] as List<dynamic>)
            .map((e) => KeypadPageConfig.fromJson(e as Map<String, dynamic>))
            .toList()
        : null;

    // Re-index existing Drive folders/files so incremental sync works right away.
    final folderDriveIds = <String, String>{};
    final allDriveFolders = await _queryFiles(
      "mimeType = '$_folderMime' and trashed = false",
      interactive: interactive,
      customClientId: customClientId,
    );
    for (final df in allDriveFolders) {
      final props = df['appProperties'] as Map? ?? const {};
      final localId = props['smartCalcFolderId'] as String?;
      if (localId != null && df['id'] != null) {
        folderDriveIds[localId] = df['id'] as String;
      }
    }

    final nextMapping = (knownMapping ?? const DriveSyncMapping()).copyWith(
      rootFolderId: rootId,
      manifestDriveId: manifestId,
      folderDriveIds: folderDriveIds,
      memoDriveIds: memoDriveIds,
      lastBackupAt: map['backedUpAt'] != null
          ? DateTime.tryParse(map['backedUpAt'] as String)
          : DateTime.now(),
      lastFolderCount: folders.length,
      lastFileCount: files.where((f) => !f.isDeleted).length,
      lastVoiceCount: restoredMemoPaths.length,
    );

    return DriveRestorePayload(
      folders: folders,
      files: files,
      drafts: drafts,
      userConstants: constants,
      userActions: actions,
      userFunctions: functions,
      userLists: userLists,
      settings: restoredSettings,
      keypads: restoredKeypads,
      mapping: nextMapping,
      restoredVoiceCount: restoredMemoPaths.length,
    );
  }

  Future<DriveRestorePayload> _restoreFromRawDriveTree({
    required String rootId,
    DriveSyncMapping? knownMapping,
    required bool interactive,
    String? customClientId,
  }) async {
    final folders = <NoteFolder>[];
    final files = <SavedNoteFile>[];
    final folderDriveIds = <String, String>{};
    final fileDriveIds = <String, String>{};
    final now = DateTime.now();

    Future<void> walkFolder(String driveFolderId, String? localParentId) async {
      final children = await _queryFiles(
        "'${_escapeQuery(driveFolderId)}' in parents and trashed = false",
        interactive: interactive,
        customClientId: customClientId,
      );
      for (final item in children) {
        final id = item['id'] as String;
        final name = item['name'] as String? ?? 'Untitled';
        final mime = item['mimeType'] as String? ?? '';
        final props = item['appProperties'] as Map? ?? const {};

        if (mime == _folderMime) {
          final localId =
              (props['smartCalcFolderId'] as String?) ?? 'drive_folder_$id';
          folders.add(NoteFolder(
            id: localId,
            name: name,
            parentId: localParentId,
            createdAt: now,
          ));
          folderDriveIds[localId] = id;
          await walkFolder(id, localId);
        } else if (name.toLowerCase().endsWith('.txt')) {
          final bytes = await _downloadFileBytes(
            id,
            interactive: interactive,
            customClientId: customClientId,
          );
          final text = utf8.decode(bytes, allowMalformed: true);
          final localId =
              (props['smartCalcFileId'] as String?) ?? 'drive_file_$id';
          final title = name.substring(0, name.length - 4);
          files.add(SavedNoteFile(
            id: localId,
            title: title,
            content: text,
            folderId: localParentId,
            createdAt: now,
            updatedAt: DateTime.tryParse(item['modifiedTime'] as String? ?? '') ??
                now,
          ));
          fileDriveIds[localId] = id;
        }
      }
    }

    await walkFolder(rootId, null);

    return DriveRestorePayload(
      folders: folders,
      files: files,
      drafts: const [],
      mapping: (knownMapping ?? const DriveSyncMapping()).copyWith(
        rootFolderId: rootId,
        folderDriveIds: folderDriveIds,
        fileDriveIds: fileDriveIds,
      ),
    );
  }
}
