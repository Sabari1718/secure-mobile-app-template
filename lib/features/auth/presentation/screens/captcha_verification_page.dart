import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secure_mobile_app_template/core/services/auth_api_service.dart';
import 'package:secure_mobile_app_template/core/services/auth_service.dart';
import 'package:secure_mobile_app_template/core/services/captcha_service.dart';
import 'package:secure_mobile_app_template/core/services/device_info_service.dart';
import 'package:secure_mobile_app_template/core/services/user_id_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:secure_mobile_app_template/features/location/presentation/providers/location_provider.dart';

/// Screen C: Ultra-Premium Holographic Secret Image Verification (Live SVA API)
class CaptchaVerificationPage extends ConsumerStatefulWidget {
  final String identifier;
  final String password;

  const CaptchaVerificationPage({
    super.key,
    required this.identifier,
    required this.password,
  });

  @override
  ConsumerState<CaptchaVerificationPage> createState() =>
      _CaptchaVerificationPageState();
}

class _CaptchaVerificationPageState
    extends ConsumerState<CaptchaVerificationPage> {
  final CaptchaService _captchaService = CaptchaService();

  CaptchaCategory? _selectedCategory;
  bool _isLoading = true;
  bool _isVerifying = false;
  List<CaptchaCategory> _categories = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _selectedCategory = null;
    });

    try {
      final categories = await _captchaService.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load images from server: $e';
      });
    }
  }

  Future<void> _handleVerifyAndProceed() async {
    if (_selectedCategory == null || _isVerifying) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      // 1. Authenticate with central API using selected captcha category ID
      debugPrint('[CaptchaVerification] Verifying with Category ID: ${_selectedCategory!.id}');
      await AuthService().login(
        identifier: widget.identifier,
        password: widget.password,
        captchaImageId: _selectedCategory!.id,
      );

      // 2. Hardware Device Binding: Lock this phone to this user account
      final locationState = ref.read(locationNotifierProvider);
      final mobileId = await DeviceInfoService.getDeviceIdentifier();
      final tenDigitUserId = await UserIdService.get10DigitUserId(widget.identifier);

      await DeviceInfoService.bindDeviceToUser(
        identifier: widget.identifier,
        tenDigitUserId: tenDigitUserId,
      );

      // 3. Trigger Gateway Login Webhook & Portal Sync
      await AuthApiService.triggerGatewayLogin(
        userId: tenDigitUserId,
        mobileId: mobileId,
        latitude: locationState.location?.latitude ?? 11.0168,
        longitude: locationState.location?.longitude ?? 76.9558,
      );

      if (!mounted) return;

      // 4. Navigate directly to the existing Home Screen
      Navigator.of(context).pushAndRemoveUntil(
        AuthPageRoute(
          page: HomeDashboardScreen(userIdentifier: widget.identifier),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        _errorMessage = e.toString().replaceAll('AuthException: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Secret Image',
      subtitle: 'Select your registered secret image to authenticate your session.',
      trailing: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
              ),
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              onPressed: _isLoading || _isVerifying ? null : _loadCategories,
              icon: const Icon(
                Icons.refresh_rounded,
                size: 18,
                color: Color(0xFF38BDF8),
              ),
              tooltip: 'Refresh Images',
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                    ),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading Security Imagery...',
                    style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Instruction Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.fingerprint_rounded,
                          size: 20,
                          color: Color(0xFF38BDF8),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tap the secret image you chose during registration.',
                            style: TextStyle(
                              color: Color(0xFFF8FAFC),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (_categories.isEmpty) ...[
                    const SizedBox(height: 40),
                    Center(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 40,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No images returned from API',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: _loadCategories,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.95,
                      ),
                      itemCount: _categories.length,
                      itemBuilder: (context, index) {
                        final category = _categories[index];
                        final isSelected = _selectedCategory?.id == category.id;

                        return GestureDetector(
                          onTap: () {
                            if (_isVerifying) return;
                            setState(() {
                              _selectedCategory = category;
                              _errorMessage = null;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFF1E293B),
                                width: isSelected ? 2.5 : 1.2,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFF0284C7).withValues(alpha: 0.5),
                                        blurRadius: 16,
                                        spreadRadius: 1,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.3),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Live Image with smooth loader
                                  Image.network(
                                    category.image,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return Container(
                                        color: const Color(0xFF0F172A),
                                        child: const Center(
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      color: const Color(0xFF0F172A),
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: Color(0xFF64748B),
                                        size: 24,
                                      ),
                                    ),
                                  ),

                                  // Subtle gradient shade at bottom for label
                                  Positioned(
                                    bottom: 0,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.transparent,
                                            Colors.black.withValues(alpha: 0.85),
                                          ],
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                        ),
                                      ),
                                      child: Text(
                                        category.categoryName.toUpperCase(),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: isSelected ? const Color(0xFF38BDF8) : const Color(0xFFE2E8F0),
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.8,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),

                                  // Cyan Tint Overlay on selection
                                  if (isSelected)
                                    Container(
                                      color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                                    ),

                                  // High-Tech Checkmark Badge
                                  if (isSelected)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
                                          ),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Color(0xFF0284C7),
                                              blurRadius: 8,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.check_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],

                  if (_errorMessage != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7F1D1D).withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, size: 16, color: Color(0xFFEF4444)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: Color(0xFFFCA5A5),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 28),

                  PremiumButton(
                    text: 'Authenticate Session',
                    icon: Icons.verified_user_rounded,
                    isLoading: _isVerifying,
                    onPressed: _selectedCategory != null ? _handleVerifyAndProceed : null,
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}
