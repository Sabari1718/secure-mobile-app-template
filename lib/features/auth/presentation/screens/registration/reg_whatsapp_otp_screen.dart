import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:secure_mobile_app_template/core/services/otp_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/otp_pin_input.dart';
import 'reg_email_screen.dart';

/// Screen B: WhatsApp 6-digit OTP Verification
class RegWhatsappOtpScreen extends StatefulWidget {
  final String mobileNumber;
  final String countryCode;
  final String verificationId;
  final String? initialOtp;

  const RegWhatsappOtpScreen({
    super.key,
    required this.mobileNumber,
    required this.countryCode,
    required this.verificationId,
    this.initialOtp,
  });

  @override
  State<RegWhatsappOtpScreen> createState() => _RegWhatsappOtpScreenState();
}

class _RegWhatsappOtpScreenState extends State<RegWhatsappOtpScreen> {
  final OtpService _otpService = OtpService();
  late String _currentVerificationId;
  String? _activeOtpHint;

  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;

  int _resendCountdown = 45;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _currentVerificationId = widget.verificationId;
    _activeOtpHint = widget.initialOtp;
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _resendCountdown = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown > 0) {
        setState(() => _resendCountdown--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _maskedPhone {
    if (widget.mobileNumber.length >= 10) {
      final start = widget.mobileNumber.substring(0, 2);
      final end = widget.mobileNumber.substring(widget.mobileNumber.length - 2);
      return '$start••••••$end';
    }
    return widget.mobileNumber;
  }

  Future<void> _handleAutoVerify(String otp) async {
    if (_isVerifying) return;

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final result = await _otpService.validateOtp(
        mobileNumber: widget.mobileNumber,
        verificationId: _currentVerificationId,
        otp: otp,
        countryCode: widget.countryCode.replaceAll('+', ''),
      );

      if (!mounted) return;

      if (result['success'] == true) {
        // INSTANTLY navigate to next screen without requiring another Continue button
        Navigator.of(context).pushReplacement(
          AuthPageRoute(
            page: RegEmailScreen(
              verifiedPhone: widget.mobileNumber,
            ),
          ),
        );
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Invalid verification code entered.';
          _isVerifying = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Verification error: $e';
        _isVerifying = false;
      });
    }
  }

  Future<void> _handleResendOtp() async {
    if (_resendCountdown > 0 || _isResending) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      final result = await _otpService.sendOtp(
        mobileNumber: widget.mobileNumber,
        countryCode: widget.countryCode.replaceAll('+', ''),
        flowType: 'WHATSAPP',
      );

      if (!mounted) return;

      if (result['success'] == true) {
        _currentVerificationId = result['verificationId']?.toString() ?? _currentVerificationId;
        final newOtp = result['debugOtp']?.toString();
        if (newOtp != null && newOtp.isNotEmpty) {
          setState(() => _activeOtpHint = newOtp);
        }
        _startCountdown();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF1E3A8A),
            content: Text('A new security code has been dispatched.'),
          ),
        );
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Failed to resend WhatsApp OTP.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Resend error: $e';
      });
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'WhatsApp Code',
      subtitle: 'Enter the 4-digit cryptographic security code dispatched to WhatsApp.',
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),

            // Encrypted WhatsApp Tunnel Holographic Badge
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
                      Icons.chat_bubble_outline_rounded,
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
                          'WHATSAPP SECURE TUNNEL',
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.countryCode} $_maskedPhone',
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
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF10B981)),
                        SizedBox(width: 4),
                        Text(
                          'Dispatched',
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

            // Frosted Glass OTP Enclave Container
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 26),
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
                    children: [
                      if (_activeOtpHint != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified_user_rounded, size: 16, color: Color(0xFF10B981)),
                              const SizedBox(width: 8),
                              Text(
                                'Passcode: $_activeOtpHint',
                                style: const TextStyle(
                                  color: Color(0xFF10B981),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Text(
                        'CRYPTOGRAPHIC PASSCODE',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 20),

                      OtpPinInput(
                        length: 4,
                        hasError: _errorMessage != null,
                        enabled: !_isVerifying,
                        onCompleted: _handleAutoVerify,
                        onChanged: (_) {
                          if (_errorMessage != null) {
                            setState(() => _errorMessage = null);
                          }
                        },
                      ),

                      if (_errorMessage != null) ...[
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 15, color: Color(0xFFEF4444)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],

                      if (_isVerifying) ...[
                        const SizedBox(height: 22),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Authenticating cryptographic signature...',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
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

            const SizedBox(height: 28),

            // Resend Countdown Row
            Center(
              child: _resendCountdown > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined, size: 14, color: Color(0xFF64748B)),
                          const SizedBox(width: 8),
                          Text(
                            'Request new code in 00:${_resendCountdown.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    )
                  : TextButton.icon(
                      onPressed: _isResending ? null : _handleResendOtp,
                      icon: _isResending
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF38BDF8)),
                      label: Text(
                        _isResending ? 'Transmitting code...' : 'Resend WhatsApp Code',
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
