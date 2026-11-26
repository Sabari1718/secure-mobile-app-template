import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Application configuration holding centralized and configurable parameters
/// for API endpoints, device identification, and security policies.
///
/// In production, these values are supplied via build-time environment variables
/// (`--dart-define`) or dynamic security configuration injection.
class AppConfig {
  AppConfig._();

  /// Resolves the optimal default API base URL depending on the running host:
  /// - Android Emulator: `http://10.0.2.2:3000/api`
  /// - Web / iOS Simulator / Desktop: `http://localhost:3000/api`
  static String get apiBaseUrl {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;

    if (!kIsWeb && Platform.isAndroid) {
      return 'http://10.0.2.2:3000/api';
    }
    return 'http://localhost:3000/api';
  }

  /// Endpoint path for verifying device location against geo-fence policies.
  static const String locationVerifyEndpoint = String.fromEnvironment(
    'LOCATION_VERIFY_ENDPOINT',
    defaultValue: '/location/verify',
  );

  /// Application identifier used for audit and telemetry.
  static const String defaultAppId = String.fromEnvironment(
    'APP_ID',
    defaultValue: 'SECURE_APP',
  );

  /// Default user identifier (registered in backend database).
  static const String defaultUserId = String.fromEnvironment(
    'DEFAULT_USER_ID',
    defaultValue: 'USER001',
  );

  /// Default registered device identifier (bound to USER001 in backend database).
  static const String defaultMobileId = String.fromEnvironment(
    'DEFAULT_MOBILE_ID',
    defaultValue: 'REGISTERED_DEVICE_ID',
  );

  /// Network timeout settings
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 15);

  /// GPS timeout duration
  static const Duration gpsTimeout = Duration(seconds: 20);

  /// Toggle mock verification response for offline demonstration/testing.
  /// When true, simulates the backend verification handshake locally.
  /// Configurable via `--dart-define=ENABLE_DEMO_MOCK=true`.
  static const bool enableDemoMock = bool.fromEnvironment(
    'ENABLE_DEMO_MOCK',
    defaultValue: false,
  );
}
