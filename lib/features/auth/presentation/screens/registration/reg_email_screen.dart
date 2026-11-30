import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:secure_mobile_app_template/core/services/email_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_text_field.dart';
import 'reg_email_otp_screen.dart';

/// Screen C: High-Security Email Identity Enclave
class RegEmailScreen extends StatefulWidget {
  final String verifiedPhone;

  const RegEmailScreen({
    super.key,
    required this.verifiedPhone,
  });

  @override
  State<RegEmailScreen> createState() => _RegEmailScreenState();
}

class _RegEmailScreenState extends State<RegEmailScreen> {
  final TextEditingController _emailController = TextEditingController();
  final EmailService _emailService = EmailService();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  bool get _isValidEmail {
    final text = _emailController.text.trim();
    return RegExp(r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$').hasMatch(text);
  }

  String get _maskedPhone {
    if (widget.verifiedPhone.length >= 10) {
      final start = widget.verifiedPhone.substring(0, 2);
      final end = widget.verifiedPhone.substring(widget.verifiedPhone.length - 2);
      return '$start••••••$end';
    }
    return widget.verifiedPhone;
  }

  Future<void> _handleContinue() async {
    final email = _emailController.text.trim();
    if (!_isValidEmail) {
      setState(() {
        _errorMessage = 'Please enter a valid email address';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _emailService.sendEmailOtp(email: email);

      if (!mounted) return;

      if (result['success'] == true) {
        Navigator.of(context).push(
          AuthPageRoute(
            page: RegEmailOtpScreen(
              verifiedPhone: widget.verifiedPhone,
              email: email,
              initialOtp: result['debugOtp']?.toString(),
            ),
          ),
        );
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Failed to send email verification code.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error initiating email verification: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Email Address',
      subtitle: 'Provide your official email address to establish dual-factor biometric security.',
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // Verified Mobile Checkpoint Holographic Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.1),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF10B981).withValues(alpha: 0.18),
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PRIMARY MOBILE VERIFIED',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '+91 $_maskedPhone',
                          style: const TextStyle(
                            color: Color(0xFFF8FAFC),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'STEP 2/4',
                      style: TextStyle(
                        color: Color(0xFF38BDF8),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Frosted Glass Card Enclave
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.22),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.14),
                        blurRadius: 28,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PremiumTextField(
                        controller: _emailController,
                        label: 'Email Identifier',
                        hintText: 'name@domain.com',
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        prefixIcon: Icons.alternate_email_rounded,
                        autofocus: true,
                        errorMessage: _errorMessage,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          } else {
                            setState(() {});
                          }
                        },
                        onSubmitted: (_) {
                          if (_isValidEmail) _handleContinue();
                        },
                      ),

                      const SizedBox(height: 18),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_clock_outlined,
                            size: 15,
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.8),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'A single-use 6-digit confirmation key will be dispatched to verify mailbox ownership.',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 32),

            PremiumButton(
              text: 'Request Email Key',
              icon: Icons.arrow_forward_rounded,
              isLoading: _isLoading,
              onPressed: _isValidEmail ? _handleContinue : null,
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
