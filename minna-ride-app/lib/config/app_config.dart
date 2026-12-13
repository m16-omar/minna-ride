import 'dart:io' show Platform;

/// Build-time settings, passed with --dart-define (see README).
class AppConfig {
  AppConfig._();

  /// Django API. Defaults reach your computer from a simulator: 10.0.2.2 on
  /// the Android emulator, 127.0.0.1 on the iOS simulator. On a real phone
  /// pass your computer's Wi-Fi IP with --dart-define=API_BASE_URL=...
  static const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static String get apiBaseUrl => _apiBaseUrlOverride.isNotEmpty
      ? _apiBaseUrlOverride
      : Platform.isIOS
          ? 'http://127.0.0.1:8000'
          : 'http://10.0.2.2:8000';

  /// Optional. With a Directions API key, routes follow real roads; without
  /// one, the app draws an approximate street-style route.
  static const directionsApiKey = String.fromEnvironment('DIRECTIONS_API_KEY');

  /// Code accepted by the offline demo login (and by the API in demo mode).
  static const demoOtp = '123456';

  /// Demo trips are sped up so a whole ride can be shown in about a minute.
  static const demoDriverApproachSeconds = 18;
  static const demoTripSeconds = 28;

  static const supportPhone = '+2348000000000';
  static const supportEmail = 'help@minnaride.ng';
  static const supportWhatsApp = '2348000000000'; // wa.me number, no plus sign
  static const emergencyNumber = '112';
}
