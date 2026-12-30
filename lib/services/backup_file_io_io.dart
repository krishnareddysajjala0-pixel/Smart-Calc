import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

Future<Uint8List?> readVoiceBytes(String filePath) async {
  try {
    if (filePath.isEmpty) return null;
    final f = File(filePath);
    if (!await f.exists()) return null;
    return await f.readAsBytes();
  } catch (_) {
    return null;
  }
}

Future<String?> writeVoiceBytes({
  required String memoId,
  required Uint8List bytes,
  required String extension,
}) async {
  try {
    final baseDir = await getApplicationSupportDirectory();
    final voiceDir = Directory('${baseDir.path}${Platform.pathSeparator}voice_notes');
    if (!await voiceDir.exists()) {
      await voiceDir.create(recursive: true);
    }
    final cleanExt = extension.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final ext = cleanExt.isEmpty ? 'm4a' : cleanExt;
    final safeId = memoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final outFile = File('${voiceDir.path}${Platform.pathSeparator}drive_$safeId.$ext');
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile.path;
  } catch (_) {
    return null;
  }
}
