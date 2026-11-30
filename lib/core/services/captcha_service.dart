import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// CaptchaCategory model
class CaptchaCategory {
  final int id;
  final String categoryName;
  final String image;

  CaptchaCategory({
    required this.id,
    required this.categoryName,
    required this.image,
  });

  factory CaptchaCategory.fromJson(Map<String, dynamic> json) {
    String rawImage = json['image']?.toString() ?? '';
    // Normalize broken/unreachable domain from API response to active host
    if (rawImage.startsWith('/')) {
      rawImage = 'https://admin.circuitpointcare.com$rawImage';
    } else if (rawImage.contains('admin.circuitpoint.net')) {
      rawImage = rawImage.replaceAll('admin.circuitpoint.net', 'admin.circuitpointcare.com');
    } else if (rawImage.contains('admin.jobes24x7.com')) {
      rawImage = rawImage.replaceAll('admin.jobes24x7.com', 'admin.circuitpointcare.com');
    }

    return CaptchaCategory(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      categoryName: json['category_name']?.toString() ?? '',
      image: rawImage,
    );
  }
}

/// Live CAPTCHA Category Service via managelogin.circuitpointcare.com
/// GET /api/outsideapis/captcha/category
/// Response: { success: true, message, data: [ { id, category_name, image, status } ] }
class CaptchaService {
  static const String categoriesUrl =
      'https://managelogin.circuitpointcare.com/api/outsideapis/captcha/category';

  Future<List<CaptchaCategory>> getCategories() async {
    try {
      debugPrint('[CaptchaService] FETCHING LIVE CATEGORIES → $categoriesUrl');

      final response = await http
          .get(
            Uri.parse(categoriesUrl),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[CaptchaService] Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final Map<String, dynamic> decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] != null) {
          final List<dynamic> data = decoded['data'];
          final categories = data
              .map((json) => CaptchaCategory.fromJson(json as Map<String, dynamic>))
              .toList();
          categories.shuffle();
          debugPrint(
              '[CaptchaService] Fetched ${categories.length} live categories successfully.');
          return categories;
        }
      }

      debugPrint('[CaptchaService] Unexpected response: ${response.body}');
      return [];
    } catch (e) {
      debugPrint('[CaptchaService] Error fetching captcha categories: $e');
      return [];
    }
  }
}

typedef SvaCaptchaService = CaptchaService;
