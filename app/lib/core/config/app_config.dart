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

  static bool get cloudConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  static bool get apiConfigured => apiBaseUrl.isNotEmpty;
}
