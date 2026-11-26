/// Standardized API exception model encapsulating HTTP and network failures
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;
  final bool isNetworkError;
  final bool isTimeout;

  const ApiException({
    required this.message,
    this.statusCode,
    this.details,
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, message: $message, isNetworkError: $isNetworkError, isTimeout: $isTimeout)';
}
