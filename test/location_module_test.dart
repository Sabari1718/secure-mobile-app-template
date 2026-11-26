import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_mobile_app_template/core/network/api_exception.dart';
import 'package:secure_mobile_app_template/features/location/domain/location_model.dart';
import 'package:secure_mobile_app_template/features/location/domain/location_repository.dart';
import 'package:secure_mobile_app_template/features/location/domain/location_verification_response.dart';
import 'package:secure_mobile_app_template/features/location/presentation/providers/location_provider.dart';

/// Test mock implementation of [LocationRepository] to simulate all hardware and network states.
class MockLocationRepository implements LocationRepository {
  bool serviceEnabled = true;
  LocationPermissionStatus permissionStatus = LocationPermissionStatus.granted;
  LocationModel? locationToReturn;
  LocationVerificationResponse? verificationResponseToReturn;
  Exception? locationException;
  Exception? verificationException;
  bool appSettingsOpened = false;
  bool locationSettingsOpened = false;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermissionStatus> checkPermission() async => permissionStatus;

  @override
  Future<LocationPermissionStatus> requestPermission() async => permissionStatus;

  @override
  Future<bool> openAppSettings() async {
    appSettingsOpened = true;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsOpened = true;
    return true;
  }

  @override
  Future<LocationModel> getCurrentLocation() async {
    if (locationException != null) {
      throw locationException!;
    }
    return locationToReturn ??
        LocationModel(
          userId: 'USER001',
          mobileId: 'REGISTERED_DEVICE_ID',
          appId: 'SECURE_APP',
          latitude: 11.0168,
          longitude: 76.9558,
          accuracy: 15.5,
          timestamp: DateTime.parse('2026-11-26T18:15:00.000Z'),
        );
  }

  @override
  Future<LocationVerificationResponse> verifyLocation(LocationModel location) async {
    if (verificationException != null) {
      throw verificationException!;
    }
    return verificationResponseToReturn ??
        const LocationVerificationResponse(
          success: true,
          locationVerified: true,
          accessGranted: true,
          message: 'Location within corporate perimeter',
          locationName: 'Corporate HQ',
          distance: 12.0,
        );
  }
}

void main() {
  group('Location Verification Models', () {
    test('LocationModel serializes into expected schema payload', () {
      final model = LocationModel(
        userId: 'USER001',
        mobileId: 'REGISTERED_DEVICE_ID',
        appId: 'SECURE_APP',
        latitude: 11.0168,
        longitude: 76.9558,
        accuracy: 15.5,
        timestamp: DateTime.parse('2026-11-26T18:15:00.000Z'),
      );

      final json = model.toJson();
      expect(json['user_id'], 'USER001');
      expect(json['mobile_id'], 'REGISTERED_DEVICE_ID');
      expect(json['app_id'], 'SECURE_APP');
      expect(json['latitude'], 11.0168);
      expect(json['longitude'], 76.9558);
      expect(json['accuracy'], 15.5);
      expect(json['timestamp'], '2026-11-26T18:15:00.000Z');
    });

    test('LocationVerificationResponse parses API response attributes correctly', () {
      final json = {
        'success': true,
        'location_verified': true,
        'access_granted': true,
        'message': 'Coordinates authorized',
        'location_name': 'Safe Zone 1',
        'distance': 14.5,
        'validity': '4 hours',
      };

      final response = LocationVerificationResponse.fromJson(json);
      expect(response.success, isTrue);
      expect(response.locationVerified, isTrue);
      expect(response.accessGranted, isTrue);
      expect(response.message, 'Coordinates authorized');
      expect(response.locationName, 'Safe Zone 1');
      expect(response.distance, 14.5);
      expect(response.validity, '4 hours');
    });
  });

  group('Scenario Testing Matrix (8 Required Scenarios)', () {
    late MockLocationRepository mockRepo;

    setUp(() {
      mockRepo = MockLocationRepository();
    });

    ProviderContainer createContainer() {
      final container = ProviderContainer(
        overrides: [
          locationRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    // Scenario 1: GPS enabled and permission granted
    test('Scenario 1: GPS enabled and permission granted triggers location acquisition and verification', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.granted;

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.isGpsEnabled, isTrue);
      expect(state.permissionStatus, LocationPermissionStatus.granted);
      expect(state.location, isNotNull);
      expect(state.location!.latitude, 11.0168);
      expect(state.verificationResponse, isNotNull);
      expect(state.verificationResponse!.accessGranted, isTrue);
    });

    // Scenario 2: GPS disabled
    test('Scenario 2: GPS disabled displays disabled state and pauses location collection', () async {
      mockRepo.serviceEnabled = false;

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.isGpsEnabled, isFalse);
      expect(state.isGpsDisabled, isTrue);
      expect(state.permissionStatus, LocationPermissionStatus.serviceDisabled);
      expect(state.location, isNull);
      expect(state.verificationResponse, isNull);
    });

    // Scenario 3: Permission denied
    test('Scenario 3: Permission denied sets status and does not collect coordinates', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.denied;

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      expect(container.read(locationNotifierProvider).permissionStatus, LocationPermissionStatus.denied);
      expect(container.read(locationNotifierProvider).location, isNull);

      // Now user explicitly clicks grant and rejects
      await notifier.requestPermission();
      final state = container.read(locationNotifierProvider);
      expect(state.permissionStatus, LocationPermissionStatus.denied);
      expect(state.location, isNull);
      expect(state.errorMessage, contains('Location permission denied'));
    });

    // Scenario 4: Permission permanently denied
    test('Scenario 4: Permission permanently denied prompts settings redirection', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.permanentlyDenied;

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      await notifier.requestPermission();
      final state = container.read(locationNotifierProvider);
      expect(state.isPermissionPermanentlyDenied, isTrue);
      expect(state.errorMessage, contains('permanently denied'));

      // Test opening settings
      await notifier.openAppSettings();
      expect(mockRepo.appSettingsOpened, isTrue);
    });

    // Scenario 5: Internet unavailable
    test('Scenario 5: Internet unavailable produces friendly network error and handles offline state', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.granted;
      mockRepo.verificationException = const ApiException(
        message: 'No internet connection detected. Please verify your connection.',
        isNetworkError: true,
      );

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.hasLocation, isTrue);
      expect(state.verificationResponse, isNull);
      expect(state.apiErrorMessage, contains('No internet connection'));
    });

    // Scenario 6: API success
    test('Scenario 6: API success grants access and populates perimeter details', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.granted;
      mockRepo.verificationResponseToReturn = const LocationVerificationResponse(
        success: true,
        locationVerified: true,
        accessGranted: true,
        message: 'Access granted: Authorized perimeter.',
        locationName: 'Downtown Financial Branch',
        distance: 5.2,
      );

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.isAccessGranted, isTrue);
      expect(state.isLocationVerified, isTrue);
      expect(state.verificationResponse!.locationName, 'Downtown Financial Branch');
      expect(state.verificationResponse!.distance, 5.2);
    });

    // Scenario 7: API failure
    test('Scenario 7: API failure / rejection handles forbidden perimeter correctly', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.granted;
      mockRepo.verificationResponseToReturn = const LocationVerificationResponse(
        success: false,
        locationVerified: false,
        accessGranted: false,
        message: 'Geofence violation: Out of approved corporate zone.',
        distance: 450.0,
      );

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.isAccessGranted, isFalse);
      expect(state.isLocationVerified, isFalse);
      expect(state.verificationResponse!.message, contains('Geofence violation'));
    });

    // Scenario 8: Location timeout
    test('Scenario 8: Location timeout handles GPS acquisition failure properly', () async {
      mockRepo.serviceEnabled = true;
      mockRepo.permissionStatus = LocationPermissionStatus.granted;
      mockRepo.locationException = const ApiException(
        message: 'GPS acquisition timed out. Please ensure you have clear sky visibility.',
        isTimeout: true,
      );

      final container = createContainer();
      final notifier = container.read(locationNotifierProvider.notifier);
      await notifier.checkInitialStatus();

      final state = container.read(locationNotifierProvider);
      expect(state.hasLocation, isFalse);
      expect(state.errorMessage, contains('GPS acquisition timed out'));
      expect(state.verificationResponse, isNull);
    });
  });
}
