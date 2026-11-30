import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import 'user_id_service.dart';

/// Centralized service to extract unique physical hardware device identifier
/// and manage strict 1-user-per-device hardware binding.
class DeviceInfoService {
  static final DeviceInfoPlugin _deviceInfoPlugin = DeviceInfoPlugin();
  static String? _cachedDeviceId;

  static const String keyBoundUserIdentifier = 'device_bound_identifier';
  static const String keyBoundUserId = 'device_bound_user_id';
  static const String keyBoundHardwareId = 'device_bound_hardware_id';

  /// Retrieves the unique hardware device identifier.
  ///
  /// - Android: Returns hardware build id e.g. `ANDROID_AP3A.240905.015.A2`
  /// - iOS: Returns identifierForVendor
  /// - Fallback / Test: Returns AppConfig.defaultMobileId
  static Future<String> getDeviceIdentifier() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }

    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfoPlugin.webBrowserInfo;
        _cachedDeviceId = 'WEB_${webInfo.userAgent.hashCode}';
        return _cachedDeviceId!;
      }

      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfoPlugin.androidInfo;
        final buildId = androidInfo.id;
        final hardware = androidInfo.hardware;

        if (buildId.isNotEmpty) {
          _cachedDeviceId = 'ANDROID_$buildId';
        } else if (hardware.isNotEmpty) {
          _cachedDeviceId = 'ANDROID_$hardware';
        } else {
          _cachedDeviceId = AppConfig.defaultMobileId;
        }
        return _cachedDeviceId!;
      }

      if (Platform.isIOS) {
        final iosInfo = await _deviceInfoPlugin.iosInfo;
        final vendorId = iosInfo.identifierForVendor;
        if (vendorId != null && vendorId.isNotEmpty) {
          _cachedDeviceId = 'IOS_$vendorId';
        } else {
          _cachedDeviceId = AppConfig.defaultMobileId;
        }
        return _cachedDeviceId!;
      }

      if (Platform.isWindows) {
        final windowsInfo = await _deviceInfoPlugin.windowsInfo;
        _cachedDeviceId = 'WIN_${windowsInfo.deviceId}';
        return _cachedDeviceId!;
      }
    } catch (e) {
      debugPrint('[DeviceInfoService] Failed to read hardware device info: $e');
    }

    _cachedDeviceId = AppConfig.defaultMobileId;
    return _cachedDeviceId!;
  }

  /// Synchronous getter with fallback if async hasn't resolved yet
  static String get cachedOrFallbackDeviceId =>
      _cachedDeviceId ?? AppConfig.defaultMobileId;

  // =========================================================================
  // 🔒 HARDWARE DEVICE BINDING ENFORCEMENT (1 Mobile = 1 User)
  // =========================================================================

  /// Binds this physical device permanently to a specific user.
  static Future<void> bindDeviceToUser({
    required String identifier,
    required String tenDigitUserId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final hardwareId = await getDeviceIdentifier();
    final cleanIdentifier = identifier.trim().toLowerCase();

    await prefs.setString(keyBoundUserIdentifier, cleanIdentifier);
    await prefs.setString(keyBoundUserId, tenDigitUserId.trim());
    await prefs.setString(keyBoundHardwareId, hardwareId);

    debugPrint(
      '[DeviceInfoService] 🔒 Device hardware bound successfully: '
      'Device=$hardwareId -> User=$cleanIdentifier ($tenDigitUserId)',
    );
  }

  /// Returns the identifier (phone or email) bound to this device, or null.
  static Future<String?> getBoundUserIdentifier() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyBoundUserIdentifier);
  }

  /// Returns the 10-digit User ID bound to this device, or null.
  static Future<String?> getBoundUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyBoundUserId);
  }

  /// Checks if this device is already bound to ANOTHER user.
  ///
  /// Returns `true` if device is bound to someone else (ACCESS DENIED).
  /// Returns `false` if device is unbound (first user) or if input matches the bound user.
  static Future<bool> isDeviceBoundToAnotherUser(String input) async {
    final boundIdentifier = await getBoundUserIdentifier();
    final boundUserId = await getBoundUserId();

    // 1. Device is fresh / not bound to anyone yet
    if (boundIdentifier == null || boundIdentifier.isEmpty) {
      return false;
    }

    final cleanInput = input.trim().toLowerCase();
    final input10Digit = await UserIdService.get10DigitUserId(cleanInput);

    // 2. Exact match with bound phone/email
    if (cleanInput == boundIdentifier) {
      return false;
    }

    // 3. Match with 10-digit User ID
    if (boundUserId != null && boundUserId.isNotEmpty) {
      if (cleanInput == boundUserId || input10Digit == boundUserId) {
        return false;
      }
    }

    // 4. Mismatch: Another user is attempting to login/register on this bound device!
    debugPrint(
      '[DeviceInfoService] ⛔ HARDWARE LOCK VIOLATION: Device is bound to '
      '$boundIdentifier ($boundUserId) but attempt was made by: $cleanInput ($input10Digit)',
    );
    return true;
  }

  /// Clears device binding (for logout/reset if authorized).
  static Future<void> clearDeviceBinding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyBoundUserIdentifier);
    await prefs.remove(keyBoundUserId);
    await prefs.remove(keyBoundHardwareId);
    debugPrint('[DeviceInfoService] Device binding cleared.');
  }
}
