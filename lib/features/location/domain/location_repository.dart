import 'location_model.dart';
import 'location_verification_response.dart';

/// Normalized domain status for device location permission
enum LocationPermissionStatus {
  notDetermined,
  granted,
  denied,
  permanentlyDenied,
  serviceDisabled,
}

/// Abstract contract for location acquisition and verification
abstract class LocationRepository {
  /// Checks whether device GPS hardware / location services are turned on.
  Future<bool> isLocationServiceEnabled();

  /// Checks existing permission without triggering system dialog.
  Future<LocationPermissionStatus> checkPermission();

  /// Requests permission from the operating system.
  Future<LocationPermissionStatus> requestPermission();

  /// Directs user to the system app settings page.
  Future<bool> openAppSettings();

  /// Directs user to device location settings.
  Future<bool> openLocationSettings();

  /// Obtains the current fresh GPS fix with accuracy and timestamp.
  Future<LocationModel> getCurrentLocation();

  /// Submits the location payload to the centralized backend API for verification.
  Future<LocationVerificationResponse> verifyLocation(LocationModel location);
}
