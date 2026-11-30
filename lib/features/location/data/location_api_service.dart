import 'package:dio/dio.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/location_model.dart';
import '../domain/location_verification_response.dart';

/// Centralized API service for location verification transactions.
///
/// Handles network communication via Dio, payload serialization,
/// and response mapping.
class LocationApiService {
  final ApiClient _apiClient;
  final String _endpoint;

  LocationApiService({
    ApiClient? apiClient,
    String? endpoint,
  })  : _apiClient = apiClient ?? ApiClient(),
        _endpoint = endpoint ?? AppConfig.locationVerifyEndpoint;

  /// Submits the current GPS coordinates and device context to the backend API.
  ///
  /// Expected Payload:
  /// ```json
  /// {
  ///   "user_id": "USER001",
  ///   "mobile_id": "REGISTERED_DEVICE_ID",
  ///   "app_id": "SECURE_APP",
  ///   "latitude": 11.0168,
  ///   "longitude": 76.9558,
  ///   "accuracy": 15.5,
  ///   "timestamp": "2026-11-26T18:15:00.000Z"
  /// }
  /// ```
  Future<LocationVerificationResponse> verifyLocation(LocationModel location) async {
    // Check if offline/demo mock mode is explicitly activated
    if (AppConfig.enableDemoMock) {
      await Future.delayed(const Duration(milliseconds: 1200));
      return LocationVerificationResponse(
        success: true,
        locationVerified: true,
        accessGranted: true,
        message: 'Security validation successful: Authorized enterprise perimeter.',
        locationName: 'Primary Corporate Headquarters (Zone Alpha)',
        distance: 12.4,
        validity: 'Valid for 4 hours',
        validUntil: DateTime.now().add(const Duration(hours: 4)),
      );
    }

    try {
      final response = await _apiClient.dio.post(
        _endpoint,
        data: location.toJson(),
      );

      if (response.data is Map<String, dynamic>) {
        return LocationVerificationResponse.fromJson(
          response.data as Map<String, dynamic>,
        );
      } else {
        throw const ApiException(
          message: 'Malformed response received from security gateway.',
        );
      }
    } on DioException catch (dioError) {
      throw _apiClient.handleDioError(dioError);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        message: 'Unexpected verification failure: ${e.toString()}',
      );
    }
  }
}
