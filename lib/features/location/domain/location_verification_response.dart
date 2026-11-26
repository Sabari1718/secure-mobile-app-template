/// Backend verification response containing security access determination.
class LocationVerificationResponse {
  final bool success;
  final bool locationVerified;
  final bool accessGranted;
  final String message;
  final String? locationName;
  final double? distance;
  final String? validity;
  final DateTime? validUntil;
  final Map<String, dynamic>? rawData;

  const LocationVerificationResponse({
    required this.success,
    required this.locationVerified,
    required this.accessGranted,
    required this.message,
    this.locationName,
    this.distance,
    this.validity,
    this.validUntil,
    this.rawData,
  });

  factory LocationVerificationResponse.fromJson(Map<String, dynamic> json) {
    // Parse valid_until if provided as timestamp string or unix timestamp
    DateTime? parsedExpiry;
    final dynamic rawExpiry = json['valid_until'] ?? json['validity'] ?? json['expires_at'];
    if (rawExpiry is String) {
      parsedExpiry = DateTime.tryParse(rawExpiry);
    } else if (rawExpiry is int) {
      parsedExpiry = DateTime.fromMillisecondsSinceEpoch(rawExpiry);
    }

    return LocationVerificationResponse(
      success: json['success'] == true,
      locationVerified: json['location_verified'] == true,
      accessGranted: json['access_granted'] == true,
      message: json['message']?.toString() ??
          (json['success'] == true
              ? 'Location verified successfully'
              : 'Location verification failed'),
      locationName: json['location_name']?.toString() ?? json['location']?.toString(),
      distance: (json['distance'] as num?)?.toDouble(),
      validity: rawExpiry?.toString(),
      validUntil: parsedExpiry,
      rawData: json,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'location_verified': locationVerified,
      'access_granted': accessGranted,
      'message': message,
      if (locationName != null) 'location_name': locationName,
      if (distance != null) 'distance': distance,
      if (validity != null) 'validity': validity,
      if (validUntil != null) 'valid_until': validUntil?.toIso8601String(),
    };
  }

  @override
  String toString() =>
      'LocationVerificationResponse(success: $success, verified: $locationVerified, accessGranted: $accessGranted, message: $message, location: $locationName)';
}
