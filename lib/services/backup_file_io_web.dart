import 'dart:convert';
import 'dart:typed_data';

Future<Uint8List?> readVoiceBytes(String filePath) async {
  try {
    if (!filePath.startsWith('data:')) return null;
    final commaIdx = filePath.indexOf(',');
    if (commaIdx < 0) return null;
    final meta = filePath.substring(0, commaIdx);
    final payload = filePath.substring(commaIdx + 1);
    if (meta.contains(';base64')) {
      return base64Decode(payload);
    }
    return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
  } catch (_) {
    return null;
  }
}

Future<String?> writeVoiceBytes({
  required String memoId,
  required Uint8List bytes,
  required String extension,
}) async {
  final ext = extension.toLowerCase();
  final mime = ext == 'm4a' || ext == 'mp4'
      ? 'audio/mp4'
      : (ext == 'wav' ? 'audio/wav' : 'audio/webm');
  return 'data:$mime;base64,${base64Encode(bytes)}';
}
