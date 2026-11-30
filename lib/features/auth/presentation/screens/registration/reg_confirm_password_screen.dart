import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_text_field.dart';
import 'reg_image_captcha_screen.dart';

/// Screen F: Confirm Password Enclave
class RegConfirmPasswordScreen extends StatefulWidget {
  final String verifiedPhone;
  final String verifiedEmail;
  final String createdPassword;

  const RegConfirmPasswordScreen({
    super.key,
    required this.verifiedPhone,
    required this.verifiedEmail,
    required this.createdPassword,
  });

  @override
  State<RegConfirmPasswordScreen> createState() => _RegConfirmPasswordScreenState();
}

class _RegConfirmPasswordScreenState extends State<RegConfirmPasswordScreen> {
  final TextEditingController _confirmController = TextEditingController();
  bool _obscureText = true;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isMatching =>
      _confirmController.text.isNotEmpty &&
      _confirmController.text == widget.createdPassword;

  void _handleContinue() {
    if (!_isMatching) return;

    Navigator.of(context).push(
      AuthPageRoute(
        page: RegImageCaptchaScreen(
          verifiedPhone: widget.verifiedPhone,
          verifiedEmail: widget.verifiedEmail,
          password: widget.createdPassword,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _confirmController.text;
    final bool hasInput = text.isNotEmpty;

    return AuthScaffold(
      title: 'Confirm Password',
      subtitle: 'Re-authenticate your master credentials to prevent accidental typography errors.',
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // Holographic Status Enclave Chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.1),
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
                      color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                    ),
                    child: const Icon(
                      Icons.sync_lock_rounded,
                      size: 16,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CREDENTIAL INTEGRITY CHECK',
                          style: TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Zero-Error Verification',
                          style: TextStyle(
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
                      'STEP 4/4',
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

            // Frosted Glass Enclave Card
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
                        controller: _confirmController,
                        label: 'Confirm Master Password',
                        hintText: 'Re-enter master password',
                        obscureText: _obscureText,
                        prefixIcon: Icons.lock_reset_rounded,
                        autofocus: true,
                        suffix: IconButton(
                          onPressed: () => setState(() => _obscureText = !_obscureText),
                          icon: Icon(
                            _obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          if (_isMatching) _handleContinue();
                        },
                      ),

                      const SizedBox(height: 18),

                      // Live Match Status Holographic Indicator
                      if (hasInput)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: _isMatching
                                ? const Color(0xFF10B981).withValues(alpha: 0.12)
                                : const Color(0xFFEF4444).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _isMatching
                                  ? const Color(0xFF10B981).withValues(alpha: 0.35)
                                  : const Color(0xFFEF4444).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _isMatching ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                size: 18,
                                color: _isMatching ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _isMatching ? 'Passwords match cryptographic signature' : 'Passwords do not match',
                                style: TextStyle(
                                  color: _isMatching ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 15,
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.8),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Please re-enter the exact password configured above.',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 12,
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
              text: 'Set Security Secret Image',
              icon: Icons.arrow_forward_rounded,
              onPressed: _isMatching ? _handleContinue : null,
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
