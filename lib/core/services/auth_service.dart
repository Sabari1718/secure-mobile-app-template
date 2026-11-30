import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}

/// Centralised Authentication Service for Secure Mobile App
///
/// Login  → POST https://managelogin.circuitpointcare.com/api/login/authenticate
/// Create → POST https://managelogin.circuitpointcare.com/api/login/create
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String keyAuthToken = 'auth_token';
  static const String keyTokenIssuedAt = 'auth_token_issued_at';
  static const String keyTokenExpiry = 'auth_token_expiry';
  static const String keyUserMainId = 'user_main_id';

  static const String _base = 'https://managelogin.circuitpointcare.com/api';
  static const String loginUrl = '$_base/login/authenticate';
  static const String registerUrl = '$_base/login/create';

  static const Duration tokenValidity = Duration(hours: 24);

  // ─── Token helpers ───────────────────────────────────────────────────────

  Future<void> saveToken(String token,
      {String? serverExpiry, String? userMainId}) async {
    final prefs = await SharedPreferences.getInstance();
    final int issuedAt = DateTime.now().millisecondsSinceEpoch;
    await prefs.setString(keyAuthToken, token);
    await prefs.setInt(keyTokenIssuedAt, issuedAt);
    if (serverExpiry != null && serverExpiry.isNotEmpty) {
      await prefs.setString(keyTokenExpiry, serverExpiry);
    }
    if (userMainId != null && userMainId.isNotEmpty) {
      await prefs.setString(keyUserMainId, userMainId);
    }
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyAuthToken);
  }

  Future<DateTime?> getTokenIssuedAt() async {
    final prefs = await SharedPreferences.getInstance();
    final int? ms = prefs.getInt(keyTokenIssuedAt);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyAuthToken);
    await prefs.remove(keyTokenIssuedAt);
    await prefs.remove(keyTokenExpiry);
    await prefs.remove(keyUserMainId);
    debugPrint('[AuthService] Token cleared.');
  }

  Future<bool> isSessionValid() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    final issuedAt = await getTokenIssuedAt();
    if (issuedAt == null) return false;
    return DateTime.now().difference(issuedAt) < tokenValidity;
  }

  // ─── Duplicate of checkUserExists (kept for backward compat) ─────────────
  Future<bool?> checkUserExists(String identifier) async {
    final clean = identifier.replaceAll(RegExp(r'\s+'), '').trim();
    final bool isEmail = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$').hasMatch(clean);
    final String endpoint = isEmail ? 'check-email' : 'check-phone';
    final String cleanId = isEmail
        ? clean
        : (clean.length > 10 ? clean.substring(clean.length - 10) : clean);

    final String url = '$_base/login/$endpoint/$cleanId';
    debugPrint('[AuthService] CHECK USER → $url');

    try {
      final response = await http
          .get(Uri.parse(url), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));

      debugPrint(
          '[AuthService] Check Status: ${response.statusCode}, Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data is Map && data['data'] != null && data['data']['exists'] == true) {
          return true;
        }
        return false;
      }
      return null;
    } catch (e) {
      debugPrint('[AuthService] checkUserExists error: $e');
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup')) {
        throw Exception('NO_INTERNET');
      }
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LOGIN (existing user)
  // POST https://managelogin.circuitpointcare.com/api/login/authenticate
  // Body: { phone_number | email, password, captcha_image_id? }
  // Response: { data: { result, code, message, data: { id, user_main_id, token, ... } } }
  // ─────────────────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
    int? captchaImageId,
  }) async {
    final clean = identifier.replaceAll(RegExp(r'\s+'), '').trim();
    final bool isEmail = clean.contains('@');

    final Map<String, dynamic> body = {
      'password': password,
    };

    if (isEmail) {
      body['email'] = clean;
    } else {
      final phone = clean.length > 10 ? clean.substring(clean.length - 10) : clean;
      body['phone_number'] = phone;
    }

    if (captchaImageId != null) {
      body['captcha_image_id'] = captchaImageId;
    }

    debugPrint('[AuthService] LOGIN → $loginUrl, body: $body');

    final response = await http
        .post(
          Uri.parse(loginUrl),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));

    debugPrint('[AuthService] Login Status: ${response.statusCode}');
    debugPrint('[AuthService] Login Body: ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;

      // Response can be nested: { data: { result, code, data: { token, user_main_id, ... } } }
      final outerData = decoded['data'];
      bool success = false;

      if (outerData is Map) {
        if (outerData['result'] == 'Success' ||
            outerData['code'] == 200 ||
            outerData['result'] == 'success') {
          success = true;
        }
      } else if (decoded['result'] == 'Success' || decoded['code'] == 200) {
        success = true;
      }

      if (success) {
        // Extract token from inner data
        final innerData = (outerData is Map) ? outerData['data'] : null;
        final String? token = (innerData is Map ? innerData['token']?.toString() : null) ??
            (outerData is Map ? outerData['token']?.toString() : null) ??
            decoded['token']?.toString();

        final String? serverExpiry = (innerData is Map ? innerData['expires_at']?.toString() : null) ??
            decoded['expires_at']?.toString();

        final String? userMainId = (innerData is Map ? innerData['user_main_id']?.toString() : null) ??
            (innerData is Map ? innerData['id']?.toString() : null);

        if (token != null && token.isNotEmpty) {
          await saveToken(token, serverExpiry: serverExpiry, userMainId: userMainId);
        }

        return decoded;
      } else {
        final errMsg = (outerData is Map ? outerData['message']?.toString() : null) ??
            decoded['message']?.toString() ??
            'Login failed. Please check your credentials.';
        throw AuthException(errMsg);
      }
    } else {
      String errMsg = 'Authentication failed (${response.statusCode})';
      try {
        final errBody = jsonDecode(response.body);
        final inner = errBody['data'] ?? errBody;
        errMsg = (inner is Map ? inner['message']?.toString() : null) ??
            errBody['message']?.toString() ??
            errMsg;
      } catch (_) {}
      throw AuthException(errMsg);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REGISTER (new user)
  // POST https://managelogin.circuitpointcare.com/api/login/create
  // Body matches the exact payload from API spec provided by user
  // Response: { data: { result, code, message, data: { id, user_main_id, ... } } }
  // ─────────────────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> register({
    required String phoneNumber,
    required String email,
    required String password,
    required String address,
    required String userName,
    String pin = '1234',
    required String captchaImage,
    required int captchaImageId,
  }) async {
    final Map<String, dynamic> body = {
      'phone_number': phoneNumber.isNotEmpty ? phoneNumber : '',
      'email': email.isNotEmpty ? email : '',
      'password': password,
      'address': address.isNotEmpty ? address : 'N/A',
      'user_name': userName.isNotEmpty ? userName : 'User',
      'created_by': userName.isNotEmpty ? userName : 'User',
      // Fields required by API spec:
      'attempt_count': 2,
      'email_otp': email.isNotEmpty,
      'mobile_otp': phoneNumber.isNotEmpty,
      'is_verified': 1,
      'last_attempt': 9,
      'otp': null,
      'status': 1,
      'user_main_id': null,
      'user_type': 'guest',
      // Address breakdown (using defaults; home screen can fill later)
      'property_type': 'Independent House',
      'house_no': null,
      'building_name': null,
      'area': null,
      'landmark': null,
      'city': null,
      'taluk': null,
      'district': null,
      'state': null,
      'pincode': null,
      'country': 'India',
      'latitude': null,
      'longitude': null,
      'location_category': 'Popular',
      // CAPTCHA (required by API spec):
      'captcha_image': captchaImage,
      'captcha_image_id': captchaImageId,
    };

    debugPrint('[AuthService] REGISTER → $registerUrl');
    debugPrint('[AuthService] Register body: $body');

    final response = await http
        .post(
          Uri.parse(registerUrl),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));

    debugPrint('[AuthService] Register Status: ${response.statusCode}');
    debugPrint('[AuthService] Register Body: ${response.body}');

    if (response.statusCode == 200 || response.statusCode == 201) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          // Check for success in nested data
          final outerData = decoded['data'];
          if (outerData is Map) {
            final innerData = outerData['data'];
            if (innerData is Map && innerData['user_main_id'] != null) {
              // Save the user_main_id returned by server
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('user_main_id', innerData['user_main_id'].toString());
              debugPrint('[AuthService] Saved user_main_id: ${innerData['user_main_id']}');
            }
          }
          return decoded;
        }
      } catch (_) {}
      return {'success': true, 'message': 'Account created successfully'};
    } else {
      String errMsg = 'Registration failed (${response.statusCode})';
      try {
        final errBody = jsonDecode(response.body);
        final inner = errBody['data'] ?? errBody;
        errMsg = (inner is Map ? inner['message']?.toString() : null) ??
            errBody['message']?.toString() ??
            errMsg;
      } catch (_) {}
      throw AuthException(errMsg);
    }
  }
}
