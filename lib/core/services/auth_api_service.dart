import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'user_id_service.dart';

/// Central Authentication API Service connecting to managelogin.circuitpointcare.com
///
/// API Map:
///   checkUserExists  → GET  /api/login/check-phone/:number  or  /api/login/check-email/:email
///   checkDevice      → POST  local backend  /device/verify-binding
///   triggerGateway   → POST  local backend  /userlogin/received
class AuthApiService {
  static const String _manageLoginBase =
      'https://managelogin.circuitpointcare.com/api';

  static int _lastGatewayTriggerTime = 0;
  static String _lastGatewayUserId = '';
  static Map<String, dynamic>? _lastGatewayResult;

  // ─────────────────────────────────────────────────────────────────────────
  // 1. CHECK IF USER EXISTS
  // GET /api/login/check-phone/:mobileNumber
  // GET /api/login/check-email/:email
  // Response: { data: { result, exists, count, multiple, users[] } }
  // ─────────────────────────────────────────────────────────────────────────
  static Future<bool?> checkUserExists(String identifier) async {
    final clean = identifier.replaceAll(RegExp(r'\s+'), '').trim();
    final bool isEmail = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$').hasMatch(clean);

    final String endpoint = isEmail ? 'check-email' : 'check-phone';
    final String cleanId = isEmail
        ? clean
        : (clean.length > 10 ? clean.substring(clean.length - 10) : clean);

    final String url = '$_manageLoginBase/login/$endpoint/$cleanId';
    debugPrint('[AuthApiService] CHECK USER → $url');

    try {
      final response = await http
          .get(Uri.parse(url), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));

      debugPrint(
          '[AuthApiService] Check User Status: ${response.statusCode}, Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);

        // Response shape: { data: { exists: bool, ... } }
        if (body is Map) {
          final data = body['data'];
          if (data is Map && data['exists'] == true) return true;
        }
        return false;
      }
      return null;
    } catch (e) {
      debugPrint('[AuthApiService] checkUserExists error: $e');
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        throw Exception('NO_INTERNET');
      }
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 2. DEVICE HARDWARE BINDING CHECK (local backend)
  // ─────────────────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> checkDeviceHardwareBinding({
    required String mobileId,
    required String userId,
  }) async {
    final resolvedUserId = await UserIdService.get10DigitUserId(userId);
    final url = '${AppConfig.apiBaseUrl}/device/verify-binding';

    try {
      final response = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'mobile_id': mobileId,
              'user_id': resolvedUserId,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else if (response.statusCode == 403) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return {
          'is_allowed': false,
          'error_code': data['error_code'] ?? 'DEVICE_HARDWARE_LOCKED',
          'message': data['message'] ?? 'Device is bound to another user',
          'bound_user_id': data['bound_user_id'],
        };
      }
      return {'is_allowed': true};
    } catch (e) {
      debugPrint('[AuthApiService] checkDeviceHardwareBinding notice: $e');
      return {'is_allowed': true};
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 3. TRIGGER GATEWAY LOGIN SYNC (local backend → mobileadmin.srivagroups.in)
  // POST local /userlogin/received → backend syncs with srivagroups portal
  // ─────────────────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> triggerGatewayLogin({
    required String userId,
    required String mobileId,
    required double latitude,
    required double longitude,
    String appId = 'SECUREAPP-44735',
    String? userName,
  }) async {
    final resolved10DigitId = await UserIdService.get10DigitUserId(userId);
    final int nowMs = DateTime.now().millisecondsSinceEpoch;

    // Debounce: prevent duplicate count increments within 12 seconds
    if (nowMs - _lastGatewayTriggerTime < 12000 &&
        _lastGatewayUserId == resolved10DigitId) {
      debugPrint(
          '[AuthApiService] Gateway trigger debounced (prevented duplicate increment)');
      return _lastGatewayResult ?? {'success': true, 'message': 'Debounced'};
    }

    _lastGatewayTriggerTime = nowMs;
    _lastGatewayUserId = resolved10DigitId;

    final url = '${AppConfig.apiBaseUrl}/userlogin/received';
    debugPrint(
        '[AuthApiService] TRIGGER GATEWAY LOGIN → $url (userId: $resolved10DigitId)');

    final payload = {
      'user_main_id': resolved10DigitId,
      'user_id': resolved10DigitId,
      'userid': resolved10DigitId,
      'mobile_id': mobileId,
      'app_id': appId,
      'latitude': latitude,
      'longitude': longitude,
      if (userName != null && userName.isNotEmpty) ...{
        'user_name': userName,
        'username': userName,
        'username_or_email': userName,
      },
    };

    try {
      final response = await http
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));

      debugPrint('[AuthApiService] Gateway Status: ${response.statusCode}');
      debugPrint('[AuthApiService] Gateway Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final res = jsonDecode(response.body) as Map<String, dynamic>;
        _lastGatewayResult = res;
        return res;
      } else {
        final errRes = {
          'success': false,
          'message': 'Gateway verification failed: ${response.statusCode}',
        };
        _lastGatewayResult = errRes;
        return errRes;
      }
    } catch (e) {
      debugPrint('[AuthApiService] triggerGatewayLogin error: $e');
      return {
        'success': false,
        'message': 'Failed to reach security gateway: $e',
      };
    }
  }
}
