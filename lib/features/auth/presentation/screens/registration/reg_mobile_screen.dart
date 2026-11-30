import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:secure_mobile_app_template/core/services/otp_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_text_field.dart';
import 'reg_whatsapp_otp_screen.dart';

/// Screen A: High-Security Mobile Registration Enclave
class RegMobileScreen extends StatefulWidget {
  final String? initialPhone;

  const RegMobileScreen({super.key, this.initialPhone});

  @override
  State<RegMobileScreen> createState() => _RegMobileScreenState();
}

class _RegMobileScreenState extends State<RegMobileScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final OtpService _otpService = OtpService();
  final String _selectedCountryCode = '+91';
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialPhone != null) {
      final clean = widget.initialPhone!.replaceAll(RegExp(r'\D'), '');
      _phoneController.text = clean.length > 10 ? clean.substring(clean.length - 10) : clean;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool get _isValidPhone {
    final clean = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    return clean.length == 10;
  }

  Future<void> _handleContinue() async {
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '').trim();
    if (phone.length != 10) {
      setState(() {
        _errorMessage = 'Please enter a valid 10-digit mobile number';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _otpService.sendOtp(
        mobileNumber: phone,
        countryCode: _selectedCountryCode.replaceAll('+', ''),
        flowType: 'WHATSAPP',
      );

      if (!mounted) return;

      if (result['success'] == true) {
        final verificationId = result['verificationId']?.toString() ?? '';
        final debugOtp = result['debugOtp']?.toString();
        Navigator.of(context).push(
          AuthPageRoute(
            page: RegWhatsappOtpScreen(
              mobileNumber: phone,
              countryCode: _selectedCountryCode,
              verificationId: verificationId,
              initialOtp: debugOtp,
            ),
          ),
        );
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Failed to send WhatsApp verification code.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error initiating verification: $e';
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
      title: 'Mobile Verification',
      subtitle: 'Enter your phone number to receive an encrypted WhatsApp verification token.',
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // Holographic Enclave Security Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0xFF10B981),
                          blurRadius: 6,
                          spreadRadius: 1.5,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'NEW ACCOUNT ENROLLMENT',
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.security_rounded,
                    color: Color(0xFF38BDF8),
                    size: 16,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Frosted Glass Form Enclave Card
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
                        controller: _phoneController,
                        label: 'Phone Number',
                        hintText: '98765 43210',
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        errorMessage: _errorMessage,
                        autofocus: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        prefix: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                          margin: const EdgeInsets.only(right: 10),
                          decoration: const BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: Color(0xFF1E293B),
                                width: 1,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                '🇮🇳',
                                style: TextStyle(fontSize: 16),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _selectedCountryCode,
                                style: const TextStyle(
                                  color: Color(0xFFE2E8F0),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          } else {
                            setState(() {});
                          }
                        },
                        onSubmitted: (_) {
                          if (_isValidPhone) _handleContinue();
                        },
                      ),

                      const SizedBox(height: 20),

                      // Information Note
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 15,
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.8),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'A single-use 6-digit cryptographic passcode will be dispatched to your WhatsApp.',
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
              text: 'Request WhatsApp OTP',
              icon: Icons.arrow_forward_rounded,
              isLoading: _isLoading,
              onPressed: _isValidPhone ? _handleContinue : null,
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
