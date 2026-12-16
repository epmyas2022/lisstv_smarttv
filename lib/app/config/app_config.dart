class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://lisstv.isaacdev.site',
  );

  static const String pocketBaseUrl = String.fromEnvironment(
    'POCKETBASE_URL',
    defaultValue: 'https://pocketbase.isaacdev.site',
  );

  static const double tvOverscanHorizontal = 48.0;
  static const double tvOverscanVertical = 28.0;
  static const String defaultProviderId = 'poseidonhd';
  static const int completionThresholdSeconds = 180;
  static const int pbSyncIntervalSeconds = 78;
  static const int localSyncIntervalSeconds = 20;
}
