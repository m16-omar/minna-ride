/// Build-time settings, passed with --dart-define (see README).
class AppConfig {
  AppConfig._();

  /// Django API. 10.0.2.2 is the host machine as seen from the Android
  /// emulator; on a real phone use your computer's LAN IP.
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Optional. With a Directions API key, routes follow real roads; without
  /// one, the app draws an approximate street-style route.
  static const directionsApiKey = String.fromEnvironment('DIRECTIONS_API_KEY');

  /// Code accepted by the offline demo login (and by the API in demo mode).
  static const demoOtp = '123456';

  /// Demo trips are sped up so a whole ride can be shown in about a minute.
  static const demoDriverApproachSeconds = 18;
  static const demoTripSeconds = 28;

  static const supportPhone = '+2348000000000';
  static const emergencyNumber = '112';
}
