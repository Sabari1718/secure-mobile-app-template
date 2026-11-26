import 'dart:io';
import 'package:dio/dio.dart';
import '../config/app_config.dart';
import 'api_exception.dart';

/// Centralized Dio HTTP client for secure network communications.
class ApiClient {
  late final Dio dio;

  ApiClient({Dio? customDio}) {
    dio = customDio ??
        Dio(
          BaseOptions(
            baseUrl: AppConfig.apiBaseUrl,
            connectTimeout: AppConfig.connectTimeout,
            receiveTimeout: AppConfig.receiveTimeout,
            sendTimeout: AppConfig.sendTimeout,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'X-App-Id': AppConfig.defaultAppId,
              'X-Client-Platform': Platform.operatingSystem,
            },
          ),
        );

    // Attach logging and security header interceptors
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Additional headers or telemetry can be injected here
          return handler.next(options);
        },
        onError: (DioException e, handler) {
          return handler.next(e);
        },
      ),
    );
  }

  /// Convert DioException to a strongly typed [ApiException]
  ApiException handleDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          message:
              'Connection timed out. Please check your network and try again.',
          isTimeout: true,
          details: error.error,
        );

      case DioExceptionType.connectionError:
        return ApiException(
          message:
              'Unable to establish a secure connection to the server. Please check your internet connectivity.',
          isNetworkError: true,
          details: error.error,
        );

      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        final responseData = error.response?.data;
        String errorMessage = 'Server responded with an error (HTTP $statusCode).';

        if (responseData is Map<String, dynamic>) {
          if (responseData.containsKey('message') &&
              responseData['message'] is String) {
            errorMessage = responseData['message'] as String;
          } else if (responseData.containsKey('error') &&
              responseData['error'] is String) {
            errorMessage = responseData['error'] as String;
          }
        }

        return ApiException(
          message: errorMessage,
          statusCode: statusCode,
          details: responseData,
        );

      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Request was cancelled.',
        );

      case DioExceptionType.unknown:
      default:
        if (error.error is SocketException) {
          return const ApiException(
            message: 'No internet connection detected. Please verify your connection.',
            isNetworkError: true,
          );
        }
        return ApiException(
          message: error.message ?? 'An unexpected network error occurred.',
          details: error.error,
        );
    }
  }
}
