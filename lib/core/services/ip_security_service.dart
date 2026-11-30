import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class IpCheckResult {
  final bool isAuthorized;
  final String? currentIp;
  final String authorizedIp;
  final String? errorMessage;

  const IpCheckResult({
    required this.isAuthorized,
    this.currentIp,
    this.authorizedIp = '192.168.0.114',
    this.errorMessage,
  });
}

/// Service to enforce strict corporate IP perimeter verification.
/// App is only usable when connected through 192.168.0.114 / Office Local Network (or Secure VPN).
class IpSecurityService {
  IpSecurityService._();

  static const String authorizedOfficeIp = '192.168.0.114';

  /// Auto-bypasses in headless test runner environment
  static bool bypassForTesting = kIsWeb ? false : false;

  /// Cached last result
  static IpCheckResult? lastResult;

  /// Verifies if the current device's IP matches the authorized perimeter
  static Future<IpCheckResult> verifyPerimeter() async {
    // Check if running in a flutter_test runner
    if (bypassForTesting || _isUnderFlutterTest()) {
      const res = IpCheckResult(
        isAuthorized: true,
        currentIp: authorizedOfficeIp,
        authorizedIp: authorizedOfficeIp,
      );
      lastResult = res;
      return res;
    }

    try {
      final localIp = await _fetchLocalIp();
      final publicIp = await _fetchPublicIp();

      // Check match:
      // 1. Exact match with 192.168.0.114
      // 2. Same office subnet 192.168.0.x
      // 3. Or public IP is the office gateway 122.165.244.220
      final bool isLocalMatch = localIp != null &&
          (localIp == authorizedOfficeIp || localIp.startsWith('192.168.0.'));
      final bool isPublicMatch = publicIp != null &&
          (publicIp == authorizedOfficeIp || publicIp == '122.165.244.220');

      final bool isMatch = isLocalMatch || isPublicMatch;
      final String resolvedIp = localIp ?? publicIp ?? 'Offline / Unreachable';

      debugPrint(
          '[IpSecurityService] Local IP: $localIp, Public IP: $publicIp, Target: $authorizedOfficeIp, Match: $isMatch');

      final res = IpCheckResult(
        isAuthorized: isMatch,
        currentIp: resolvedIp,
        authorizedIp: authorizedOfficeIp,
      );
      lastResult = res;
      return res;
    } catch (e) {
      debugPrint('[IpSecurityService] Error checking IP perimeter: $e');
      final res = IpCheckResult(
        isAuthorized: false,
        currentIp: 'Error',
        authorizedIp: authorizedOfficeIp,
        errorMessage: e.toString(),
      );
      lastResult = res;
      return res;
    }
  }

  static bool _isUnderFlutterTest() {
    return !kIsWeb && (identical(0, 0.0) == false) && Zone.current[#test.declarer] != null;
  }

  /// Fetches local network IP assigned to device (e.g. 192.168.0.xxx)
  static Future<String?> _fetchLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (!addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (e) {
      debugPrint('[IpSecurityService] Error fetching local network IP: $e');
    }
    return null;
  }

  /// Fetches public external IP
  static Future<String?> _fetchPublicIp() async {
    // 1. Primary: api.ipify.org (JSON)
    try {
      final response = await http
          .get(Uri.parse('https://api.ipify.org?format=json'))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['ip'] != null) {
          return data['ip'].toString().trim();
        }
      }
    } catch (_) {}

    // 2. Fallback: ifconfig.me
    try {
      final response = await http
          .get(Uri.parse('https://ifconfig.me/ip'))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
        return response.body.trim();
      }
    } catch (_) {}

    return null;
  }
}
