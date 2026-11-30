import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:secure_mobile_app_template/core/services/auth_api_service.dart';
import 'package:secure_mobile_app_template/core/services/device_info_service.dart';
import 'package:secure_mobile_app_template/core/services/otp_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_text_field.dart';
import 'password_page.dart';
import 'registration/reg_mobile_screen.dart';
import 'registration/reg_whatsapp_otp_screen.dart';

/// Screen A: High-End Executive Cyber-Banking Login Identification
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final TextEditingController _identifierController = TextEditingController();
  final OtpService _otpService = OtpService();

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _identifierController.dispose();
    super.dispose();
  }

  bool get _isEmail {
    final text = _identifierController.text.trim();
    return text.contains('@');
  }

  bool get _isValidInput {
    final text = _identifierController.text.trim();
    if (text.isEmpty) return false;
    if (_isEmail) {
      return RegExp(r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$').hasMatch(text);
    } else {
      final digits = text.replaceAll(RegExp(r'\D'), '');
      return digits.length == 10;
    }
  }

  Future<void> _handleContinue() async {
    final rawInput = _identifierController.text.trim();
    if (!_isValidInput) {
      setState(() {
        _errorMessage = _isEmail
            ? 'Please enter a valid email address.'
            : 'Please enter a valid 10-digit mobile number or email.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Hardware Device Binding Check: Enforce 1 user per physical mobile device
      final isBoundToOther = await DeviceInfoService.isDeviceBoundToAnotherUser(rawInput);
      if (isBoundToOther) {
        final boundUser = await DeviceInfoService.getBoundUserIdentifier();
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showDeviceLockedDialog(boundUser ?? 'Another Registered User');
        return;
      }

      // Check with backend hardware registry
      final mobileId = await DeviceInfoService.getDeviceIdentifier();
      final bindingCheck = await AuthApiService.checkDeviceHardwareBinding(
        mobileId: mobileId,
        userId: rawInput,
      );
      if (bindingCheck['is_allowed'] == false) {
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showDeviceLockedDialog(bindingCheck['bound_user_id']?.toString() ?? 'Another Registered User');
        return;
      }

      // 2. Query Central Database: Check if user already exists
      final userExists = await AuthApiService.checkUserExists(rawInput);

      if (!mounted) return;

      if (userExists == true) {
        // EXISTING REGISTERED USER: Route directly to Password Screen (No OTP, No registration screens)
        Navigator.of(context).push(
          AuthPageRoute(
            page: PasswordPage(identifier: rawInput),
          ),
        );
      } else {
        // NEW USER: Route to New User Registration Flow
        if (!_isEmail) {
          final phone = rawInput.replaceAll(RegExp(r'\D'), '');
          final otpResult = await _otpService.sendOtp(
            mobileNumber: phone,
            countryCode: '91',
            flowType: 'WHATSAPP',
          );
          if (!mounted) return;

          if (otpResult['success'] == true) {
            final verificationId = otpResult['verificationId']?.toString() ?? '';
            final debugOtp = otpResult['debugOtp']?.toString();
            Navigator.of(context).push(
              AuthPageRoute(
                page: RegWhatsappOtpScreen(
                  mobileNumber: phone,
                  countryCode: '+91',
                  verificationId: verificationId,
                  initialOtp: debugOtp,
                ),
              ),
            );
          } else {
            Navigator.of(context).push(
              AuthPageRoute(
                page: RegMobileScreen(initialPhone: phone),
              ),
            );
          }
        } else {
          Navigator.of(context).push(
            AuthPageRoute(
              page: const RegMobileScreen(),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Connection notice: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showDeviceLockedDialog(String boundUser) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: AlertDialog(
          backgroundColor: const Color(0xFF0F172A).withValues(alpha: 0.95),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                ),
                child: const Icon(Icons.shield_outlined, color: Color(0xFFEF4444), size: 22),
              ),
              const SizedBox(width: 12),
              const Text(
                'DEVICE LOCKED',
                style: TextStyle(
                  color: Color(0xFFF8FAFC),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Hardware Security Violation',
                  style: TextStyle(
                    color: Color(0xFFEF4444),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This mobile device is bound to account ($boundUser).\n\nStrict 1-User Policy: Access with a different identifier is permanently denied.',
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(
                'Acknowledge',
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBack: false,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),

            // Iconic Central Cyber-Vault Emblem
            Center(
              child: SizedBox(
                width: 130,
                height: 130,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer Pulsing Neon Rings
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: _pulseAnimation.value,
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                                  blurRadius: 30,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    // Inner Hex Core
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2563EB).withValues(alpha: 0.45),
                            blurRadius: 20,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.lock_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Headlines
            const Text(
              'Secure App Access',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFFFFFFF),
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your registered mobile number or email address to authenticate your session.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 1.45,
              ),
            ),

            const SizedBox(height: 32),

            // Floating Frosted Glass Card
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF334155).withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PremiumTextField(
                        controller: _identifierController,
                        label: 'IDENTIFIER',
                        hintText: 'Mobile number or email',
                        prefixIcon: _isEmail ? Icons.email_outlined : Icons.phone_iphone_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        errorMessage: _errorMessage,
                        autofocus: false,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          } else {
                            setState(() {});
                          }
                        },
                        onSubmitted: (_) {
                          if (_isValidInput) _handleContinue();
                        },
                      ),

                      if (_identifierController.text.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _isValidInput
                                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                    : const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _isEmail ? 'EMAIL IDENTIFIER' : 'MOBILE IDENTIFIER',
                                style: TextStyle(
                                  color: _isValidInput ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 36),

            // Executive Continue Button
            PremiumButton(
              text: 'Authenticate Account',
              icon: Icons.arrow_forward_rounded,
              isLoading: _isLoading,
              onPressed: _isValidInput ? _handleContinue : null,
            ),

            const SizedBox(height: 28),

            // Footer Security Telemetry Info
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.verified_user_rounded,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Text(
                  'TLS 1.3 • HARDWARE SECURE ENCLAVE BOUND',
                  style: TextStyle(
                    color: const Color(0xFF64748B).withValues(alpha: 0.9),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
