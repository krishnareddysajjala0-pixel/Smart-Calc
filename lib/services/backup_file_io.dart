import 'dart:typed_data';
import 'backup_file_io_stub.dart'
    if (dart.library.io) 'backup_file_io_io.dart'
    if (dart.library.js_interop) 'backup_file_io_web.dart' as impl;

/// Cross-platform audio attachment byte reader/writer for Google Drive sync.
class BackupFileIo {
  BackupFileIo._();

  static Future<Uint8List?> readVoiceBytes(String filePath) =>
      impl.readVoiceBytes(filePath);

  static Future<String?> writeVoiceBytes({
    required String memoId,
    required Uint8List bytes,
    required String extension,
  }) =>
      impl.writeVoiceBytes(
        memoId: memoId,
        bytes: bytes,
        extension: extension,
      );
}
