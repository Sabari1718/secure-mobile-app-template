/// Core entity representing captured GPS coordinates and device context.
class LocationModel {
  final String userId;
  final String mobileId;
  final String appId;
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime timestamp;

  const LocationModel({
    required this.userId,
    required this.mobileId,
    required this.appId,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.timestamp,
  });

  /// Serializes into the backend API expected schema:
  /// {
  ///   "user_id": "USER001",
  ///   "mobile_id": "REGISTERED_DEVICE_ID",
  ///   "app_id": "SECURE_APP",
  ///   "latitude": 11.0168,
  ///   "longitude": 76.9558,
  ///   "accuracy": 15.5,
  ///   "timestamp": "ISO_8601_TIMESTAMP"
  /// }
  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'mobile_id': mobileId,
      'app_id': appId,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'timestamp': timestamp.toUtc().toIso8601String(),
    };
  }

  factory LocationModel.fromJson(Map<String, dynamic> json) {
    return LocationModel(
      userId: json['user_id']?.toString() ?? '',
      mobileId: json['mobile_id']?.toString() ?? '',
      appId: json['app_id']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      accuracy: (json['accuracy'] as num?)?.toDouble() ?? 0.0,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  LocationModel copyWith({
    String? userId,
    String? mobileId,
    String? appId,
    double? latitude,
    double? longitude,
    double? accuracy,
    DateTime? timestamp,
  }) {
    return LocationModel(
      userId: userId ?? this.userId,
      mobileId: mobileId ?? this.mobileId,
      appId: appId ?? this.appId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  String toString() =>
      'LocationModel(lat: $latitude, lon: $longitude, acc: $accuracy m, time: $timestamp)';
}
