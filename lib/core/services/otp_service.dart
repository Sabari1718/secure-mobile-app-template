import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Production WhatsApp OTP Service via managelogin.circuitpointcare.com
class OtpService {
  static const String _baseUrl = 'https://managelogin.circuitpointcare.com/api';

  /// Sends a 6-digit OTP to the user's WhatsApp number.
  /// POST https://managelogin.circuitpointcare.com/api/send-whatsapp-otp
  /// Body: { mobileNumber, phone_number }
  /// Response: { success: true, message, data: { phone_number, timeout } }
  Future<Map<String, dynamic>> sendOtp({
    required String mobileNumber,
    String countryCode = '91',
    String flowType = 'WHATSAPP',
  }) async {
    try {
      final cleanNumber = mobileNumber.replaceAll(RegExp(r'\D'), '').trim();
      final targetMobile = cleanNumber.length > 10
          ? cleanNumber.substring(cleanNumber.length - 10)
          : cleanNumber;

      final uri = Uri.parse('$_baseUrl/send-whatsapp-otp');
      final payload = {
        'mobileNumber': targetMobile,
        'phone_number': targetMobile,
      };

      debugPrint('[OtpService] SEND WHATSAPP OTP → $uri, payload: $payload');

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 30));

      debugPrint('[OtpService] SEND STATUS: ${response.statusCode}, BODY: ${response.body}');

      if (response.body.trim().isEmpty) {
        return {'success': false, 'message': 'Empty response from WhatsApp gateway.'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final isSuccess = data['success'] == true;

      if (isSuccess) {
        final innerData = data['data'];
        final String? debugOtp = innerData is Map
            ? (innerData['debugOtp']?.toString() ?? innerData['otp']?.toString())
            : null;

        return {
          'success': true,
          'message': data['message'] ?? 'WhatsApp OTP sent successfully.',
          // No verificationId for this API — we pass phone_number on verify
          'verificationId': targetMobile,
          'debugOtp': debugOtp,
          'timeout': innerData is Map ? innerData['timeout']?.toString() ?? '60' : '60',
          'data': data,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to send WhatsApp OTP.',
        };
      }
    } catch (e) {
      debugPrint('[OtpService] Send OTP error: $e');
      final isOffline = e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup') ||
          e.toString().contains('TimeoutException');
      return {
        'success': false,
        'message': isOffline
            ? 'No internet connection. Please enable Mobile Data or Wi-Fi.'
            : 'Network error sending OTP: $e',
      };
    }
  }

  /// Validates the 6-digit OTP entered by the user.
  /// POST https://managelogin.circuitpointcare.com/api/verify-whatsapp-otp
  /// Body: { mobileNumber, phone_number, code, otp }
  /// Response: { success: true, message }
  Future<Map<String, dynamic>> validateOtp({
    required String mobileNumber,
    required String verificationId, // This is the phone number for this API
    required String otp,
    String countryCode = '91',
  }) async {
    try {
      final cleanNumber = mobileNumber.replaceAll(RegExp(r'\D'), '').trim();
      final targetMobile = cleanNumber.length > 10
          ? cleanNumber.substring(cleanNumber.length - 10)
          : cleanNumber;

      final uri = Uri.parse('$_baseUrl/verify-whatsapp-otp');
      final payload = {
        'mobileNumber': targetMobile,
        'phone_number': targetMobile,
        'code': otp.trim(),
        'otp': otp.trim(),
      };

      debugPrint('[OtpService] VERIFY WHATSAPP OTP → $uri, payload: $payload');

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 25));

      debugPrint('[OtpService] VERIFY STATUS: ${response.statusCode}, BODY: ${response.body}');

      if (response.body.trim().isEmpty) {
        return {'success': false, 'message': 'Empty response from WhatsApp gateway.'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final isSuccess = data['success'] == true;

      return {
        'success': isSuccess,
        'message': data['message'] ??
            (isSuccess ? 'WhatsApp OTP verified successfully.' : 'Invalid verification code.'),
        'data': data,
      };
    } catch (e) {
      debugPrint('[OtpService] Validate OTP error: $e');
      return {
        'success': false,
        'message': 'Verification error: $e',
      };
    }
  }
}
