/// Application-wide constants for ClutterX.
abstract final class AppConstants {
  static const String appName = 'ClutterX';
  static const String applicationId = 'com.clutterx.app';
  static const String versionName = '1.0.0';
  static const String versionCode = '1';

  static const String itemsStorageKey = 'clutterx.items.v1';
  static const String themeStorageKey = 'clutterx.theme_mode.v1';
  static const String onboardingStorageKey = 'clutterx.onboarding_completed.v1';
  static const String processingHistoryStorageKey =
      'clutterx.processing_history.v1';
  static const String apiBaseUrlStorageKey = 'clutterx.api_base_url.v1';
  static const String offlineModeStorageKey = 'clutterx.offline_mode.v1';
  static const String autoDetectPhotosStorageKey =
      'clutterx.auto_detect_photos.v1';
  static const String replaceOriginalsStorageKey =
      'clutterx.replace_originals.v1';

  static const String defaultApiBaseUrl = String.fromEnvironment(
    'CLUTTERX_API_URL',
    defaultValue: 'https://api.clutterx.app',
  );
  static const String defaultApiKey = String.fromEnvironment(
    'CLUTTERX_API_KEY',
    defaultValue: '',
  );
}
