import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/services/device_info_service.dart';
import '../domain/location_model.dart';
import '../domain/location_repository.dart';
import '../domain/location_verification_response.dart';
import 'location_api_service.dart';

/// Concrete implementation of [LocationRepository] utilizing Geolocator and [LocationApiService].
class LocationRepositoryImpl implements LocationRepository {
  final LocationApiService _apiService;
  final String _userId;
  final String _mobileId;
  final String _appId;

  LocationRepositoryImpl({
    LocationApiService? apiService,
    String? userId,
    String? mobileId,
    String? appId,
  })  : _apiService = apiService ?? LocationApiService(),
        _userId = userId ?? AppConfig.defaultUserId,
        _mobileId = mobileId ?? AppConfig.defaultMobileId,
        _appId = appId ?? AppConfig.defaultAppId;

  @override
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (e) {
      return false;
    }
  }

  @override
  Future<LocationPermissionStatus> checkPermission() async {
    final serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionStatus.serviceDisabled;
    }

    final permission = await Geolocator.checkPermission();
    return _mapPermission(permission);
  }

  @override
  Future<LocationPermissionStatus> requestPermission() async {
    final serviceEnabled = await isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionStatus.serviceDisabled;
    }

    final permission = await Geolocator.requestPermission();
    return _mapPermission(permission);
  }

  @override
  Future<bool> openAppSettings() async {
    return await Geolocator.openAppSettings();
  }

  @override
  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }

  @override
  Future<LocationModel> getCurrentLocation() async {
    // 1. Check if location services are enabled
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const ApiException(
        message: 'Location services (GPS) are disabled. Please enable GPS to proceed.',
      );
    }

    // 2. Check permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const ApiException(
          message: 'Location permission was denied by user.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const ApiException(
        message:
            'Location permission is permanently denied. Please enable it in device settings.',
      );
    }

    // 3. Request fresh GPS location (do not use cached position)
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: AppConfig.gpsTimeout,
        ),
      );

      final resolvedMobileId = (_mobileId != AppConfig.defaultMobileId && _mobileId.isNotEmpty)
          ? _mobileId
          : await DeviceInfoService.getDeviceIdentifier();

      return LocationModel(
        userId: _userId,
        mobileId: resolvedMobileId,
        appId: _appId,
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        timestamp: position.timestamp,
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'GPS acquisition timed out. Please ensure you have clear sky visibility.',
        isTimeout: true,
      );
    } catch (e) {
      throw ApiException(
        message: 'Failed to acquire device location: ${e.toString()}',
      );
    }
  }

  @override
  Future<LocationVerificationResponse> verifyLocation(LocationModel location) async {
    return await _apiService.verifyLocation(location);
  }

  LocationPermissionStatus _mapPermission(LocationPermission permission) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationPermissionStatus.granted;
      case LocationPermission.denied:
        return LocationPermissionStatus.denied;
      case LocationPermission.deniedForever:
        return LocationPermissionStatus.permanentlyDenied;
      case LocationPermission.unableToDetermine:
        return LocationPermissionStatus.notDetermined;
    }
  }
}
