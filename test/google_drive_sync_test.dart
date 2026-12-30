import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:krishcalc/models/note_models.dart';
import 'package:krishcalc/services/google_drive_service.dart';
import 'package:krishcalc/state/app_controller.dart';
import 'package:krishcalc/ui/home_screen.dart';
import 'package:krishcalc/ui/screens/google_drive_backup_screen.dart';
import 'package:krishcalc/ui/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DriveEntry {
  final String id;
  String name;
  String mimeType;
  List<String> parents;
  Map<String, String> appProperties;
  bool trashed;
  Uint8List bytes;
  DateTime modifiedTime;

  _DriveEntry({
    required this.id,
    required this.name,
    required this.mimeType,
    this.parents = const [],
    this.appProperties = const {},
    Uint8List? bytes,
    DateTime? modifiedTime,
  })  : trashed = false,
        bytes = bytes ?? Uint8List(0),
        modifiedTime = modifiedTime ?? DateTime.now();

  Map<String, dynamic> toMetaJson() => {
        'id': id,
        'name': name,
        'mimeType': mimeType,
        'parents': parents,
        'trashed': trashed,
        'appProperties': appProperties,
        'modifiedTime': modifiedTime.toIso8601String(),
      };
}

class _FakeDriveServer {
  final Map<String, _DriveEntry> entries = {};
  int _seq = 1;
  bool forceNextUnauthorized = false;

  late final MockClient httpClient = MockClient(_handle);

  Future<http.Response> _handle(http.Request req) async {
    final authHeader = req.headers['Authorization'] ?? '';
    if (forceNextUnauthorized || authHeader == 'Bearer expired_token') {
      forceNextUnauthorized = false;
      return http.Response('{"error":{"code":401}}', 401);
    }
    if (!authHeader.startsWith('Bearer ')) {
      return http.Response('{"error":{"code":401}}', 401);
    }

    final uri = req.url;
    final path = uri.path;

    // Upload or update multipart
    if (path.startsWith('/upload/drive/v3/files')) {
      final existingId = path == '/upload/drive/v3/files'
          ? null
          : path.substring('/upload/drive/v3/files/'.length);
      final contentType = req.headers['Content-Type'] ?? '';
      final bMatch = RegExp(r'boundary=([^\s;]+)').firstMatch(contentType);
      final boundary = bMatch!.group(1)!;
      final parsed = _parseMultipart(req.bodyBytes, boundary);
      final meta = parsed.meta;
      final bytes = parsed.bytes;

      if (existingId != null && entries.containsKey(existingId)) {
        final cur = entries[existingId]!;
        if (meta['name'] is String) cur.name = meta['name'] as String;
        if (meta['appProperties'] is Map) {
          cur.appProperties = (meta['appProperties'] as Map)
              .map((k, v) => MapEntry(k.toString(), v.toString()));
        }
        final addP = uri.queryParameters['addParents'];
        if (addP != null && addP.isNotEmpty) {
          cur.parents = [addP];
        }
        cur.bytes = bytes;
        cur.modifiedTime = DateTime.now();
        return http.Response(json.encode(cur.toMetaJson()), 200);
      }

      final newId = 'drv_${_seq++}';
      final entry = _DriveEntry(
        id: newId,
        name: meta['name'] as String? ?? 'file',
        mimeType: parsed.mediaContentType,
        parents: (meta['parents'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        appProperties: (meta['appProperties'] as Map? ?? const {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
        bytes: bytes,
      );
      entries[newId] = entry;
      return http.Response(json.encode(entry.toMetaJson()), 200);
    }

    // List / search files
    if (path == '/drive/v3/files' && req.method == 'GET') {
      final q = uri.queryParameters['q'] ?? '';
      final matched = entries.values.where((e) => _matchesQuery(e, q)).toList();
      return http.Response(
        json.encode({
          'files': matched.map((e) => e.toMetaJson()).toList(),
        }),
        200,
      );
    }

    // Create folder / metadata
    if (path == '/drive/v3/files' && req.method == 'POST') {
      final meta = json.decode(req.body) as Map<String, dynamic>;
      final newId = 'drv_${_seq++}';
      final entry = _DriveEntry(
        id: newId,
        name: meta['name'] as String? ?? 'Folder',
        mimeType:
            meta['mimeType'] as String? ?? 'application/vnd.google-apps.folder',
        parents: (meta['parents'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        appProperties: (meta['appProperties'] as Map? ?? const {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
      );
      entries[newId] = entry;
      return http.Response(json.encode(entry.toMetaJson()), 200);
    }

    // Single file metadata / download / patch
    if (path.startsWith('/drive/v3/files/')) {
      final id = path.substring('/drive/v3/files/'.length);
      final entry = entries[id];
      if (entry == null) {
        return http.Response('{"error":{"code":404}}', 404);
      }
      if (req.method == 'GET' && uri.queryParameters['alt'] == 'media') {
        return http.Response.bytes(entry.bytes, 200);
      }
      if (req.method == 'GET') {
        return http.Response(json.encode(entry.toMetaJson()), 200);
      }
      if (req.method == 'PATCH') {
        final meta = json.decode(req.body) as Map<String, dynamic>;
        if (meta['trashed'] is bool) entry.trashed = meta['trashed'] as bool;
        if (meta['name'] is String) entry.name = meta['name'] as String;
        if (meta['appProperties'] is Map) {
          entry.appProperties = (meta['appProperties'] as Map)
              .map((k, v) => MapEntry(k.toString(), v.toString()));
        }
        final addP = uri.queryParameters['addParents'];
        if (addP != null && addP.isNotEmpty) {
          entry.parents = [addP];
        }
        return http.Response(json.encode(entry.toMetaJson()), 200);
      }
    }

    return http.Response('Not found', 404);
  }

  bool _matchesQuery(_DriveEntry e, String q) {
    if (q.contains('trashed = false') && e.trashed) return false;
    final parentM = RegExp(r"'([^']+)' in parents").firstMatch(q);
    if (parentM != null && !e.parents.contains(parentM.group(1)!)) {
      return false;
    }
    final nameM = RegExp(r"name = '([^']*)'").firstMatch(q);
    if (nameM != null && e.name != nameM.group(1)!) return false;
    if (q.contains("mimeType = 'application/vnd.google-apps.folder'") &&
        e.mimeType != 'application/vnd.google-apps.folder') {
      return false;
    }
    if (q.contains("mimeType != 'application/vnd.google-apps.folder'") &&
        e.mimeType == 'application/vnd.google-apps.folder') {
      return false;
    }
    final propM = RegExp(
      r"appProperties has \{ key='([^']+)' and value='([^']+)' \}",
    ).firstMatch(q);
    if (propM != null) {
      if (e.appProperties[propM.group(1)!] != propM.group(2)!) return false;
    }
    return true;
  }

  ({Map<String, dynamic> meta, Uint8List bytes, String mediaContentType})
      _parseMultipart(Uint8List raw, String boundary) {
    final sep = utf8.encode('--$boundary');
    final firstSep = _indexOf(raw, sep, 0);
    final secondSep = _indexOf(raw, sep, firstSep + sep.length);
    final thirdSep = _indexOf(raw, sep, secondSep + sep.length);

    final part1 = raw.sublist(firstSep + sep.length + 2, secondSep - 2);
    final part2 = raw.sublist(secondSep + sep.length + 2, thirdSep - 2);

    final crlfcrlf = utf8.encode('\r\n\r\n');
    final p1Split = _indexOf(part1, crlfcrlf, 0);
    final metaJsonStr = utf8.decode(part1.sublist(p1Split + 4));

    final p2Split = _indexOf(part2, crlfcrlf, 0);
    final p2Headers = utf8.decode(part2.sublist(0, p2Split));
    final ctMatch = RegExp(r'Content-Type:\s*(.+)').firstMatch(p2Headers);
    final mediaType = ctMatch?.group(1)?.trim() ?? 'application/octet-stream';
    final mediaBytes = Uint8List.fromList(part2.sublist(p2Split + 4));

    return (
      meta: json.decode(metaJsonStr) as Map<String, dynamic>,
      bytes: mediaBytes,
      mediaContentType: mediaType,
    );
  }

  int _indexOf(List<int> haystack, List<int> needle, int start) {
    for (int i = start; i <= haystack.length - needle.length; i++) {
      var ok = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          ok = false;
          break;
        }
      }
      if (ok) return i;
    }
    return -1;
  }
}

class _FakeAuthProvider implements DriveAuthProvider {
  bool signedIn;
  String token = 'valid_token_1';
  int invalidateCalls = 0;
  final DriveAccountSession session = const DriveAccountSession(
    email: 'krish@example.com',
    displayName: 'Krish',
  );

  _FakeAuthProvider({this.signedIn = false});

  @override
  Future<DriveAccountSession> connectInteractive({String? customClientId}) async {
    signedIn = true;
    return session;
  }

  @override
  Future<void> disconnect() async {
    signedIn = false;
  }

  @override
  Future<String?> getAccessToken({
    bool interactive = false,
    String? customClientId,
  }) async {
    if (!signedIn) return null;
    return token;
  }

  @override
  Future<void> invalidateToken(String oldToken) async {
    invalidateCalls++;
    token = 'valid_token_${invalidateCalls + 1}';
  }

  @override
  Future<DriveAccountSession?> restoreSession({String? customClientId}) async {
    return signedIn ? session : null;
  }
}

void main() {
  test('Google Drive mirrors nested folders, saves notes & binary audio, refreshes 401, and restores after reinstall',
      () async {
    SharedPreferences.setMockInitialValues({});
    final server = _FakeDriveServer();
    final fakeLocalAudio = <String, Uint8List>{
      '/local/voice_1.m4a': Uint8List.fromList([11, 22, 33, 44, 55]),
    };

    final auth1 = _FakeAuthProvider();
    final driveSvc1 = GoogleDriveBackupService(
      auth: auth1,
      httpClient: server.httpClient,
      readVoiceBytes: (path) async => fakeLocalAudio[path],
      writeVoiceBytes: ({required memoId, required bytes, required extension}) async {
        final out = '/restored/${memoId}_$extension';
        fakeLocalAudio[out] = bytes;
        return out;
      },
    );

    final ctrl1 = AppController(driveService: driveSvc1);
    await ctrl1.init();

    // Create parent and nested child folder + save notes & voice attachment
    await ctrl1.createFolder('Work');
    final workId = ctrl1.folders.first.id;
    await ctrl1.createFolder('Taxes', parentId: workId);
    final taxesId = ctrl1.folders.last.id;

    ctrl1.updateText('100 + 50');
    await ctrl1.addVoiceMemo(
      VoiceMemoAttachment(
        id: 'm1',
        filePath: '/local/voice_1.m4a',
        title: 'Receipt Clip',
        durationMs: 2500,
        createdAt: DateTime(2026, 12, 30),
      ),
    );
    await ctrl1.saveCurrentAsFile('GST Summary', folderId: taxesId);

    await ctrl1.newFile();
    ctrl1.updateText('500 * 3');
    await ctrl1.saveCurrentAsFile('Root Note');

    // Simulate expired access token once to verify automatic 401 refresh & retry
    server.forceNextUnauthorized = true;
    final session = await ctrl1.connectGoogleDrive();
    expect(session?.email, 'krish@example.com');
    expect(auth1.invalidateCalls, greaterThanOrEqualTo(1));
    expect(ctrl1.settings.googleDriveAutoBackup, isTrue);

    // Verify mirrored folder hierarchy on Drive:
    // Smart Calc Backup -> Work -> Taxes -> GST Summary.txt + Receipt Clip_m1.m4a
    final root = server.entries.values
        .firstWhere((e) => !e.trashed && e.name == 'Smart Calc Backup');
    final workDrive = server.entries.values.firstWhere(
        (e) => !e.trashed && e.name == 'Work' && e.parents.contains(root.id));
    final taxesDrive = server.entries.values.firstWhere((e) =>
        !e.trashed && e.name == 'Taxes' && e.parents.contains(workDrive.id));
    final gstTxt = server.entries.values.firstWhere((e) =>
        !e.trashed &&
        e.name == 'GST Summary.txt' &&
        e.parents.contains(taxesDrive.id));
    final audioEntry = server.entries.values.firstWhere((e) =>
        !e.trashed &&
        e.appProperties['smartCalcMemoId'] == 'm1' &&
        e.parents.contains(taxesDrive.id));

    expect(utf8.decode(gstTxt.bytes), contains('Total:'));
    expect(audioEntry.bytes, equals(Uint8List.fromList([11, 22, 33, 44, 55])));

    // Soft-delete Root Note and re-sync -> Root Note.txt gets trashed cleanly
    final rootFile =
        ctrl1.activeFiles.firstWhere((f) => f.title == 'Root Note');
    await ctrl1.softDeleteFile(rootFile.id);
    await ctrl1.syncToGoogleDriveNow(interactive: false);
    final rootTxtEntries = server.entries.values
        .where((e) => e.name == 'Root Note.txt')
        .toList();
    expect(rootTxtEntries.single.trashed, isTrue);

    ctrl1.dispose();

    // Simulate clean reinstall: fresh SharedPreferences & brand new AppController
    SharedPreferences.setMockInitialValues({});
    final auth2 = _FakeAuthProvider(signedIn: true);
    final driveSvc2 = GoogleDriveBackupService(
      auth: auth2,
      httpClient: server.httpClient,
      readVoiceBytes: (path) async => fakeLocalAudio[path],
      writeVoiceBytes: ({required memoId, required bytes, required extension}) async {
        final out = '/reinstalled_drive/${memoId}_$extension';
        fakeLocalAudio[out] = bytes;
        return out;
      },
    );

    final ctrl2 = AppController(driveService: driveSvc2);
    await ctrl2.init();
    // Wait for silent session restore + remote inspection
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(ctrl2.isDriveConnected, isTrue);
    expect(ctrl2.shouldOfferInitialDriveRestore, isTrue);
    expect(ctrl2.driveRemoteSummary?.folderCount, 2);
    expect(ctrl2.driveRemoteSummary?.fileCount, 1);
    expect(ctrl2.driveRemoteSummary?.voiceCount, 1);

    final payload = await ctrl2.restoreFromGoogleDrive(
      restoreSettings: true,
      replaceExisting: true,
    );
    expect(payload, isNotNull);
    expect(ctrl2.folders.length, 2);
    expect(ctrl2.activeFiles.length, 1);
    final restoredFile = ctrl2.activeFiles.single;
    expect(restoredFile.title, 'GST Summary');
    expect(restoredFile.folderId, taxesId);
    expect(restoredFile.voiceMemos.single.filePath, '/reinstalled_drive/m1_m4a');
    expect(
      fakeLocalAudio['/reinstalled_drive/m1_m4a'],
      equals(Uint8List.fromList([11, 22, 33, 44, 55])),
    );
    ctrl2.dispose();
  });

  testWidgets('GoogleDriveBackupScreen, Settings tile & HomeScreen restore banner work smoothly on 390x844',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final server = _FakeDriveServer();

    // Seed Drive with an existing backup using first controller
    final authSeed = _FakeAuthProvider(signedIn: true);
    final seedCtrl = AppController(
      driveService: GoogleDriveBackupService(
        auth: authSeed,
        httpClient: server.httpClient,
        readVoiceBytes: (_) async => null,
        writeVoiceBytes: ({required memoId, required bytes, required extension}) async => null,
      ),
    );
    await seedCtrl.init();
    await seedCtrl.createFolder('Bills');
    seedCtrl.updateText('250 + 750');
    await seedCtrl.saveCurrentAsFile(
      'Electricity',
      folderId: seedCtrl.folders.single.id,
    );
    await seedCtrl.syncToGoogleDriveNow(interactive: true);
    seedCtrl.dispose();

    // Launch fresh reinstall UI
    SharedPreferences.setMockInitialValues({});
    final authUi = _FakeAuthProvider(signedIn: true);
    final uiCtrl = AppController(
      driveService: GoogleDriveBackupService(
        auth: authUi,
        httpClient: server.httpClient,
        readVoiceBytes: (_) async => null,
        writeVoiceBytes: ({required memoId, required bytes, required extension}) async => null,
      ),
    );
    await uiCtrl.init();

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(controller: uiCtrl),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('drive_restore_banner')), findsOneWidget);

    // Tap RESTORE in banner -> opens GoogleDriveBackupScreen
    await tester.tap(find.text('RESTORE'));
    await tester.pumpAndSettle();
    expect(find.byType(GoogleDriveBackupScreen), findsOneWidget);
    expect(find.text('krish@example.com'), findsOneWidget);

    // Trigger Restore Data flow and verify backup folders/files recover
    await tester.tap(find.byKey(const Key('drive_restore_now_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Restore from Google Drive'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm_drive_restore_btn')));
    await tester.pumpAndSettle();

    expect(uiCtrl.folders.map((f) => f.name), contains('Bills'));
    expect(uiCtrl.activeFiles.map((f) => f.title), contains('Electricity'));
    expect(find.text('Google Cloud OAuth Setup Info'), findsNothing);
    expect(find.textContaining('SHA-1'), findsNothing);

    // Also verify SettingsScreen renders the Google Drive Backup & Restore tile cleanly
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: SettingsScreen(controller: uiCtrl),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings_google_drive_tile')),
      200,
    );
    expect(find.byKey(const Key('settings_google_drive_tile')), findsOneWidget);
    expect(find.textContaining('krish@example.com'), findsOneWidget);
  });
}
