import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_text_field.dart';
import 'reg_image_captcha_screen.dart';

/// Screen E: Clean 6-Digit Password & Confirmation Screen
class RegCreatePasswordScreen extends StatefulWidget {
  final String verifiedPhone;
  final String verifiedEmail;
  final String userName;
  final String address;

  const RegCreatePasswordScreen({
    super.key,
    required this.verifiedPhone,
    required this.verifiedEmail,
    this.userName = 'User',
    this.address = 'Office Perimeter',
  });

  @override
  State<RegCreatePasswordScreen> createState() => _RegCreatePasswordScreenState();
}

class _RegCreatePasswordScreenState extends State<RegCreatePasswordScreen> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _hasValidPassword =>
      _passwordController.text.trim().length >= 4;

  bool get _isMatching =>
      _hasValidPassword &&
      _passwordController.text.trim() == _confirmController.text.trim();

  void _handleContinue() {
    if (!_isMatching) return;

    Navigator.of(context).push(
      AuthPageRoute(
        page: RegImageCaptchaScreen(
          verifiedPhone: widget.verifiedPhone,
          verifiedEmail: widget.verifiedEmail,
          password: _passwordController.text.trim(),
          userName: widget.userName,
          address: widget.address,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final password = _passwordController.text.trim();
    final confirm = _confirmController.text.trim();
    final bool hasConfirmInput = confirm.isNotEmpty;
    final bool hasMismatch = hasConfirmInput && (password != confirm);

    final contact = widget.verifiedPhone.isNotEmpty
        ? widget.verifiedPhone
        : widget.verifiedEmail;
    final displayAccount = (widget.userName.isNotEmpty && widget.userName != 'User')
        ? '${widget.userName} ($contact)'
        : contact;

    return AuthScaffold(
      title: 'Create Password',
      subtitle: 'Set a secure password to protect your account.',
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // Account Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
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
                      Icons.shield_outlined,
                      size: 16,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SECURITY CREDENTIALS FOR',
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          displayAccount,
                          style: const TextStyle(
                            color: Color(0xFFF8FAFC),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF10B981)),
                        SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Frosted Glass Form Card Enclave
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
                      // 1. Password Field
                      PremiumTextField(
                        controller: _passwordController,
                        label: 'Enter Password',
                        hintText: 'Enter password',
                        obscureText: _obscurePassword,
                        prefixIcon: Icons.lock_outline_rounded,
                        keyboardType: TextInputType.visiblePassword,
                        autofocus: true,
                        suffix: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),

                      const SizedBox(height: 20),

                      // 2. Confirm Password Field
                      PremiumTextField(
                        controller: _confirmController,
                        label: 'Confirm Password',
                        hintText: 'Re-enter password',
                        obscureText: _obscureConfirm,
                        prefixIcon: Icons.lock_reset_rounded,
                        keyboardType: TextInputType.visiblePassword,
                        suffix: IconButton(
                          onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                          icon: Icon(
                            _obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          if (_isMatching) _handleContinue();
                        },
                      ),

                      const SizedBox(height: 16),

                      // Matching status feedback
                      if (hasMismatch) ...[
                        const Row(
                          children: [
                            Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFEF4444)),
                            SizedBox(width: 6),
                            Text(
                              'Passwords do not match',
                              style: TextStyle(
                                color: Color(0xFFEF4444),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ] else if (_isMatching) ...[
                        const Row(
                          children: [
                            Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF10B981)),
                            SizedBox(width: 6),
                            Text(
                              'Passwords match perfectly',
                              style: TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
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

            const SizedBox(height: 32),

            PremiumButton(
              text: 'Set Password & Continue',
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
