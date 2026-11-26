import '../../domain/location_model.dart';
import '../../domain/location_repository.dart';
import '../../domain/location_verification_response.dart';

/// State object representing the complete lifecycle of location permission,
/// coordinate acquisition, and backend security verification.
class LocationState {
  final bool isGpsChecking;
  final bool isGpsEnabled;
  final LocationPermissionStatus permissionStatus;
  final LocationModel? location;
  final LocationVerificationResponse? verificationResponse;
  final bool isLoadingLocation;
  final bool isVerifying;
  final String? errorMessage;
  final String? apiErrorMessage;

  const LocationState({
    this.isGpsChecking = false,
    this.isGpsEnabled = true,
    this.permissionStatus = LocationPermissionStatus.notDetermined,
    this.location,
    this.verificationResponse,
    this.isLoadingLocation = false,
    this.isVerifying = false,
    this.errorMessage,
    this.apiErrorMessage,
  });

  bool get hasLocation => location != null;
  bool get isPermissionGranted =>
      permissionStatus == LocationPermissionStatus.granted;
  bool get isPermissionPermanentlyDenied =>
      permissionStatus == LocationPermissionStatus.permanentlyDenied;
  bool get isPermissionDenied =>
      permissionStatus == LocationPermissionStatus.denied;
  bool get isGpsDisabled => !isGpsEnabled;
  bool get isBusy => isLoadingLocation || isVerifying || isGpsChecking;

  bool get isAccessGranted =>
      verificationResponse != null && verificationResponse!.accessGranted;
  bool get isLocationVerified =>
      verificationResponse != null && verificationResponse!.locationVerified;

  LocationState copyWith({
    bool? isGpsChecking,
    bool? isGpsEnabled,
    LocationPermissionStatus? permissionStatus,
    LocationModel? location,
    bool clearLocation = false,
    LocationVerificationResponse? verificationResponse,
    bool clearVerification = false,
    bool? isLoadingLocation,
    bool? isVerifying,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? apiErrorMessage,
    bool clearApiErrorMessage = false,
  }) {
    return LocationState(
      isGpsChecking: isGpsChecking ?? this.isGpsChecking,
      isGpsEnabled: isGpsEnabled ?? this.isGpsEnabled,
      permissionStatus: permissionStatus ?? this.permissionStatus,
      location: clearLocation ? null : (location ?? this.location),
      verificationResponse: clearVerification
          ? null
          : (verificationResponse ?? this.verificationResponse),
      isLoadingLocation: isLoadingLocation ?? this.isLoadingLocation,
      isVerifying: isVerifying ?? this.isVerifying,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      apiErrorMessage: clearApiErrorMessage
          ? null
          : (apiErrorMessage ?? this.apiErrorMessage),
    );
  }
}
