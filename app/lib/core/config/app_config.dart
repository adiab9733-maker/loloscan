/// Build-time configuration. Values come from `--dart-define` so no secret
/// ever lives in source. The Supabase anon key is public by design (RLS
/// protects data); service-role keys must never be passed here.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// FastAPI processing service (OCR fallback, Office conversion, AI).
  static const apiBaseUrl = String.fromEnvironment('LOLOSCAN_API_URL');

  /// free | premium | pro | personal. `personal` unlocks every on-device
  /// feature without billing, for a private self-built copy.
  static const edition = String.fromEnvironment('LOLOSCAN_EDITION', defaultValue: 'free');

  /// OAuth client ids for the user's own cloud drives. Client ids are public
  /// identifiers, not secrets; each provider needs the app registered with
  /// redirect `com.loloscan.app:/oauth2redirect` (see CLOUD_SETUP.md).
  static const googleServerClientId = String.fromEnvironment('LOLOSCAN_GOOGLE_SERVER_CLIENT_ID');
  static const googleDriveEnabled = bool.fromEnvironment('LOLOSCAN_GOOGLE_DRIVE', defaultValue: true);
  static const oneDriveClientId = String.fromEnvironment('LOLOSCAN_ONEDRIVE_CLIENT_ID');
  static const dropboxAppKey = String.fromEnvironment('LOLOSCAN_DROPBOX_APP_KEY');
  static const boxClientId = String.fromEnvironment('LOLOSCAN_BOX_CLIENT_ID');
  static const oauthRedirect = 'com.loloscan.app:/oauth2redirect';

  static bool get cloudConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  static bool get apiConfigured => apiBaseUrl.isNotEmpty;
}
