/// Configuration & developer constants for Smart Calc Google Drive OAuth sync.
class GoogleDriveConfig {
  GoogleDriveConfig._();

  static const String driveFileScope =
      'https://www.googleapis.com/auth/drive.file';
  static const String backupRootFolderName = 'Smart Calc Backup';
  static const String manifestFileName = 'smart_calc_manifest.json';

  static const String androidPackageName = 'com.krish.calc';
  static const String uploadKeySha1 =
      'D7:3B:1F:F8:CF:49:6E:7D:2B:5C:74:83:0A:DF:C9:F0:D8:A3:5C:C8';
  static const String debugKeySha1 =
      'D9:64:C2:8A:2D:91:16:9B:40:FC:6D:82:17:D1:59:C2:16:11:C5:F3';
  static const String webOrigin = 'https://web.smartcalc.workers.dev';

  /// Compiled-in Web OAuth 2.0 Client ID (used as `clientId` on Web and
  /// `serverClientId` on Android). Can be supplied via
  /// `--dart-define=GOOGLE_WEB_CLIENT_ID=...` at build time or customized in
  /// Settings -> Google Drive Backup -> OAuth Setup.
  static const String buildTimeWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '374070536064-ejv1209h4q6cgeesgokb77mvnm59h5li.apps.googleusercontent.com',
  );

  static String resolveWebClientId([String? customOverride]) {
    final overrideClean = customOverride?.trim() ?? '';
    if (overrideClean.isNotEmpty) return overrideClean;
    return buildTimeWebClientId.trim();
  }
}
