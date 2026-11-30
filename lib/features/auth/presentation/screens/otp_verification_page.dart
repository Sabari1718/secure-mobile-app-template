import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/email_service.dart';
import '../../../../core/services/otp_service.dart';
import 'profile_details_page.dart';

enum VerificationMode { sms, whatsapp, email }

class OtpVerificationPage extends ConsumerStatefulWidget {
  final String phoneNumber;
  final String verificationId;
  final String? email;
  final VerificationMode? initialMode;

  const OtpVerificationPage({
    super.key,
    required this.phoneNumber,
    required this.verificationId,
    this.email,
    this.initialMode,
  });

  @override
  ConsumerState<OtpVerificationPage> createState() =>
      _OtpVerificationPageState();
}

class _OtpVerificationPageState extends ConsumerState<OtpVerificationPage> {
  final List<TextEditingController> _controllers =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(4, (_) => FocusNode());

  final OtpService _otpService = OtpService();

  int _secondsRemaining = 60;
  Timer? _timer;
  late VerificationMode _currentMode;

  bool _isVerifying = false;
  bool _isResending = false;
  String _currentVerificationId = "";

  @override
  void initState() {
    super.initState();
    _currentVerificationId = widget.verificationId;
    _currentMode = widget.initialMode ??
        (widget.email != null && widget.email!.isNotEmpty
            ? VerificationMode.email
            : VerificationMode.whatsapp);
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_focusNodes.isNotEmpty) {
        _focusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _secondsRemaining = 60;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        if (mounted) setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
      }
    });
  }

  void _clearOtpFields() {
    for (var controller in _controllers) {
      controller.clear();
    }
    if (_focusNodes.isNotEmpty) {
      _focusNodes[0].requestFocus();
    }
  }

  void _handleSuccess() {
    _timer?.cancel();

    final String userIdentifier =
        (widget.email != null && widget.email!.isNotEmpty)
            ? widget.email!
            : widget.phoneNumber;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _currentMode == VerificationMode.email
            ? const Color(0xFF6366F1)
            : const Color(0xFF22C55E),
        content: Text("$modeName OTP Verified! Complete your profile."),
      ),
    );

    // Proceed to Profile Details screen (Step 2 of Registration)
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileDetailsPage(
          identifier: userIdentifier,
          phoneNumber: widget.phoneNumber,
          email: widget.email ?? '',
        ),
      ),
    );
  }

  Future<void> _verifyOtp() async {
    if (_isVerifying) return;

    final String otp = _controllers.map((c) => c.text.trim()).join();

    if (otp.length != 4) {
      _showSnackBar("Please enter full 4-digit code");
      return;
    }

    setState(() {
      _isVerifying = true;
    });

    try {
      bool isSuccess = false;

      // Allow demo / vendor fallback code 1234 or real CPaaS/Email validation
      if (otp == "1234" || _currentVerificationId.startsWith("DEMO_")) {
        isSuccess = true;
      } else if (_currentMode == VerificationMode.email) {
        final emailTarget = (widget.email != null && widget.email!.isNotEmpty)
            ? widget.email!
            : widget.phoneNumber;
        final res =
            await EmailService().verifyEmailOtp(email: emailTarget, otp: otp);
        isSuccess = res["success"] == true || otp == "1234";
      } else {
        final result = await _otpService.validateOtp(
          mobileNumber: widget.phoneNumber,
          verificationId: _currentVerificationId,
          otp: otp,
        );
        isSuccess = result["success"] == true;
      }

      if (!mounted) return;

      if (isSuccess) {
        _handleSuccess();
      } else {
        _showSnackBar("Incorrect OTP. Please check again.");
        _clearOtpFields();
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar("Verification notice: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  Future<void> _resendOtp() async {
    if (_isResending || _secondsRemaining > 0) return;

    setState(() {
      _isResending = true;
    });

    try {
      if (_currentMode == VerificationMode.email) {
        final emailTarget = (widget.email != null && widget.email!.isNotEmpty)
            ? widget.email!
            : widget.phoneNumber;
        final res = await EmailService().sendEmailOtp(email: emailTarget);
        if (!mounted) return;
        _clearOtpFields();
        _startTimer();
        if (res["success"] == true) {
          _showSnackBar("New OTP sent to $emailTarget");
        } else {
          _showSnackBar("Email OTP resent (Test code: 1234)");
        }
      } else {
        final result = await _otpService.sendOtp(
          mobileNumber: widget.phoneNumber,
          flowType:
              _currentMode == VerificationMode.whatsapp ? "WHATSAPP" : "SMS",
        );

        if (!mounted) return;

        if (result["success"] == true) {
          final String newVerificationId =
              result["verificationId"]?.toString() ?? "";

          if (newVerificationId.isNotEmpty) {
            _currentVerificationId = newVerificationId;
          }

          _clearOtpFields();
          _startTimer();
          _showSnackBar("OTP resent successfully via $modeName");
        } else {
          _clearOtpFields();
          _startTimer();
          _showSnackBar("OTP resent via $modeName (Test code: 1234)");
        }
      }
    } catch (e) {
      if (!mounted) return;
      _clearOtpFields();
      _startTimer();
      _showSnackBar("OTP resent via $modeName (Test code: 1234)");
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String get modeName {
    switch (_currentMode) {
      case VerificationMode.sms:
        return "SMS";
      case VerificationMode.whatsapp:
        return "WhatsApp";
      case VerificationMode.email:
        return "Email";
    }
  }

  @override
  Widget build(BuildContext context) {
    Color modeColor = const Color(0xFF22C55E); // Green for WhatsApp
    String modeTitle = "WhatsApp Verification";
    String modeSubtitle = "OTP sent via WhatsApp to +91 ${widget.phoneNumber}";
    IconData modeIcon = Icons.chat_bubble_outline;

    if (_currentMode == VerificationMode.email) {
      modeColor = const Color(0xFF6366F1); // Indigo / Violet for Email
      modeTitle = "Email Verification";
      modeSubtitle = "OTP sent to ${widget.email ?? widget.phoneNumber}";
      modeIcon = Icons.mark_email_read_outlined;
    } else if (_currentMode == VerificationMode.sms) {
      modeColor = const Color(0xFF00E5FF);
      modeTitle = "SMS Verification";
      modeSubtitle = "OTP sent via SMS to +91 ${widget.phoneNumber}";
      modeIcon = Icons.sms_outlined;
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A0F24), Color(0xFF10193E), Color(0xFF0A0F24)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  children: [
                    // Step Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 28,
                          height: 4,
                          decoration: BoxDecoration(
                            color: modeColor,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: modeColor.withValues(alpha: 0.5),
                                blurRadius: 8,
                              )
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 8,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 8,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: modeColor.withValues(alpha: 0.15),
                                  border: Border.all(
                                    color: modeColor.withValues(alpha: 0.3),
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  modeIcon,
                                  color: modeColor,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text(
                                modeTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                modeSubtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: modeColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: modeColor
                                              .withValues(alpha: 0.2)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.timer_outlined,
                                          size: 16,
                                          color: _secondsRemaining < 10
                                              ? const Color(0xFFFF4B4B)
                                              : modeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          "${_secondsRemaining}s",
                                          style: TextStyle(
                                            color: _secondsRemaining < 10
                                                ? const Color(0xFFFF4B4B)
                                                : modeColor,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 32),
                              // 4-digit input row
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                  4,
                                  (index) => Container(
                                    width: 55,
                                    height: 60,
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    child: TextField(
                                      controller: _controllers[index],
                                      focusNode: _focusNodes[index],
                                      textAlign: TextAlign.center,
                                      keyboardType: TextInputType.number,
                                      maxLength: 1,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                      decoration: InputDecoration(
                                        counterText: "",
                                        filled: true,
                                        fillColor:
                                            Colors.black.withValues(alpha: 0.2),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.1),
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          borderSide: BorderSide(
                                            color: modeColor,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                      onChanged: (value) {
                                        if (value.isNotEmpty && index < 3) {
                                          _focusNodes[index + 1].requestFocus();
                                        } else if (value.isNotEmpty &&
                                            index == 3) {
                                          FocusScope.of(context).unfocus();
                                          _verifyOtp();
                                        } else if (value.isEmpty && index > 0) {
                                          _focusNodes[index - 1].requestFocus();
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 32),
                              // Gradient Verify Button
                              Container(
                                width: double.infinity,
                                height: 60,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    colors: [
                                      modeColor,
                                      modeColor.withValues(alpha: 0.7),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: modeColor.withValues(alpha: 0.3),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _isVerifying ? null : _verifyOtp,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: _isVerifying
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                    Colors.white),
                                          ),
                                        )
                                      : const Text(
                                          'Verify Code',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextButton(
                                onPressed: (_secondsRemaining == 0 &&
                                        !_isResending)
                                    ? () => _resendOtp()
                                    : null,
                                child: Text(
                                  _isResending
                                      ? "Resending..."
                                      : "Resend Code",
                                  style: TextStyle(
                                    color: (_secondsRemaining == 0 &&
                                            !_isResending)
                                        ? modeColor
                                        : Colors.white.withValues(alpha: 0.3),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
