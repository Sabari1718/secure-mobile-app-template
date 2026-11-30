import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Production Email OTP Service via managelogin.circuitpointcare.com
class EmailService {
  static const String _baseUrl = 'https://managelogin.circuitpointcare.com/api';

  /// Sends a 6-digit OTP to the user's email.
  /// POST https://managelogin.circuitpointcare.com/api/send-otp
  /// Body: { email }
  /// Response: { success: true, message: "OTP sent successfully!" }
  Future<Map<String, dynamic>> sendEmailOtp({
    required String email,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/send-otp');
      final payload = {'email': email.trim()};

      debugPrint('[EmailService] SEND EMAIL OTP → $uri, email: ${email.trim()}');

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

      debugPrint('[EmailService] SEND STATUS: ${response.statusCode}, BODY: ${response.body}');

      if (response.body.trim().isEmpty) {
        return {'success': false, 'message': 'Empty response from email gateway.'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final isSuccess = data['success'] == true;

      final innerData = data['data'];
      final String? debugOtp = innerData is Map
          ? (innerData['debugOtp']?.toString() ?? innerData['otp']?.toString())
          : (data['otp']?.toString());

      return {
        'success': isSuccess,
        'debugOtp': debugOtp,
        'message': data['message'] ??
            (isSuccess ? 'OTP sent successfully!' : 'Failed to send email OTP.'),
      };
    } catch (e) {
      debugPrint('[EmailService] Send OTP error: $e');
      final isOffline = e.toString().contains('SocketException') ||
          e.toString().contains('Failed host lookup') ||
          e.toString().contains('TimeoutException');
      return {
        'success': false,
        'message': isOffline
            ? 'No internet connection. Please enable Mobile Data or Wi-Fi.'
            : 'Network error sending email OTP: $e',
      };
    }
  }

  /// Verifies the 6-digit OTP entered by the user for email.
  /// POST https://managelogin.circuitpointcare.com/api/verify-otp
  /// Body: { email, otp }
  /// Response: { success: true, message: "verified", data: { result, code, message } }
  Future<Map<String, dynamic>> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/verify-otp');
      final payload = {
        'email': email.trim(),
        'otp': otp.trim(),
      };

      debugPrint('[EmailService] VERIFY EMAIL OTP → $uri, payload: $payload');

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

      debugPrint('[EmailService] VERIFY STATUS: ${response.statusCode}, BODY: ${response.body}');

      if (response.body.trim().isEmpty) {
        return {'success': false, 'message': 'Empty response from email gateway.'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final isSuccess = data['success'] == true;

      // Also check nested data.result == "Success"
      final inner = data['data'];
      final innerSuccess = inner is Map &&
          (inner['result'] == 'Success' || inner['code'] == 200);

      return {
        'success': isSuccess || innerSuccess,
        'message': data['message'] ??
            (isSuccess ? 'Email verified successfully.' : 'Invalid email OTP.'),
        'data': data,
      };
    } catch (e) {
      debugPrint('[EmailService] Verify OTP error: $e');
      return {
        'success': false,
        'message': 'Email OTP verification error: $e',
      };
    }
  }
}
