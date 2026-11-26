import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/location_api_service.dart';
import '../../data/location_repository_impl.dart';
import '../../domain/location_model.dart';
import '../../domain/location_repository.dart';
import '../../domain/location_verification_response.dart';
import 'location_state.dart';

/// Dependency injection providers
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

final locationApiServiceProvider = Provider<LocationApiService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return LocationApiService(apiClient: apiClient);
});

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  final apiService = ref.watch(locationApiServiceProvider);
  return LocationRepositoryImpl(apiService: apiService);
});

final locationNotifierProvider =
    NotifierProvider<LocationNotifier, LocationState>(LocationNotifier.new);

/// Riverpod 3.x Notifier orchestrating permission checks, GPS coordinate acquisition,
/// and backend verification API transactions.
class LocationNotifier extends Notifier<LocationState> {
  late LocationRepository _repository;

  @override
  LocationState build() {
    _repository = ref.watch(locationRepositoryProvider);
    // Schedule initial permission and GPS status evaluation on mount
    Future.microtask(() => checkInitialStatus());
    return const LocationState();
  }

  /// Explicitly allows injecting repository for tests
  void setRepositoryForTesting(LocationRepository repository) {
    _repository = repository;
  }

  /// Initial entry point when screen mounts:
  /// Verifies GPS hardware status and active permission.
  Future<void> checkInitialStatus() async {
    state = state.copyWith(isGpsChecking: true, clearErrorMessage: true);

    try {
      final gpsEnabled = await _repository.isLocationServiceEnabled();
      if (!gpsEnabled) {
        state = state.copyWith(
          isGpsChecking: false,
          isGpsEnabled: false,
          permissionStatus: LocationPermissionStatus.serviceDisabled,
        );
        return;
      }

      final permission = await _repository.checkPermission();
      state = state.copyWith(
        isGpsChecking: false,
        isGpsEnabled: true,
        permissionStatus: permission,
      );

      // If already granted, automatically fetch fresh GPS location and verify
      if (permission == LocationPermissionStatus.granted) {
        await captureLocationAndVerify();
      }
    } catch (e) {
      state = state.copyWith(
        isGpsChecking: false,
        errorMessage: 'Failed to initialize location subsystem: $e',
      );
    }
  }

  /// Explicitly requests location permission from user.
  Future<void> requestPermission() async {
    state = state.copyWith(
      clearErrorMessage: true,
      clearApiErrorMessage: true,
    );

    // Verify hardware GPS state first
    final gpsEnabled = await _repository.isLocationServiceEnabled();
    if (!gpsEnabled) {
      state = state.copyWith(
        isGpsEnabled: false,
        permissionStatus: LocationPermissionStatus.serviceDisabled,
        errorMessage: 'Location services are disabled on this device. Please turn on GPS.',
      );
      return;
    }

    try {
      final status = await _repository.requestPermission();
      state = state.copyWith(
        isGpsEnabled: true,
        permissionStatus: status,
      );

      if (status == LocationPermissionStatus.granted) {
        await captureLocationAndVerify();
      } else if (status == LocationPermissionStatus.permanentlyDenied) {
        state = state.copyWith(
          errorMessage:
              'Location permission has been permanently denied. Please enable it in system app settings.',
        );
      } else if (status == LocationPermissionStatus.denied) {
        state = state.copyWith(
          errorMessage:
              'Location permission denied. A secure location fix is required to verify your environment.',
        );
      }
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Permission request encountered an error: $e',
      );
    }
  }

  /// Acquires a fresh high-accuracy GPS fix and immediately initiates backend verification.
  Future<void> captureLocationAndVerify() async {
    state = state.copyWith(
      isLoadingLocation: true,
      clearErrorMessage: true,
      clearApiErrorMessage: true,
      clearVerification: true,
    );

    try {
      final LocationModel location = await _repository.getCurrentLocation();
      state = state.copyWith(
        isLoadingLocation: false,
        location: location,
      );

      // Trigger backend verification
      await verifyLocation(location);
    } on ApiException catch (apiEx) {
      state = state.copyWith(
        isLoadingLocation: false,
        errorMessage: apiEx.message,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingLocation: false,
        errorMessage: 'Error acquiring device location: $e',
      );
    }
  }

  /// Submits the captured coordinates to the backend Location API.
  Future<void> verifyLocation([LocationModel? targetLocation]) async {
    final locationToVerify = targetLocation ?? state.location;
    if (locationToVerify == null) {
      state = state.copyWith(
        errorMessage: 'No active GPS coordinates available to verify.',
      );
      return;
    }

    state = state.copyWith(
      isVerifying: true,
      clearApiErrorMessage: true,
    );

    try {
      final LocationVerificationResponse response =
          await _repository.verifyLocation(locationToVerify);

      state = state.copyWith(
        isVerifying: false,
        verificationResponse: response,
      );
    } on ApiException catch (apiEx) {
      state = state.copyWith(
        isVerifying: false,
        apiErrorMessage: apiEx.message,
      );
    } catch (e) {
      state = state.copyWith(
        isVerifying: false,
        apiErrorMessage: 'Network verification failed: $e',
      );
    }
  }

  /// Navigates to app details settings
  Future<void> openAppSettings() async {
    await _repository.openAppSettings();
  }

  /// Navigates to device GPS settings
  Future<void> openLocationSettings() async {
    await _repository.openLocationSettings();
  }

  /// Retries the complete check and acquisition workflow
  Future<void> retry() async {
    await checkInitialStatus();
    if (state.isPermissionGranted && state.isGpsEnabled) {
      await captureLocationAndVerify();
    } else if (state.isGpsEnabled &&
        state.permissionStatus != LocationPermissionStatus.permanentlyDenied) {
      await requestPermission();
    }
  }

  void clearErrors() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearApiErrorMessage: true,
    );
  }
}
