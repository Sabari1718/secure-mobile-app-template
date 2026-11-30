import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/auth_api_service.dart';
import '../../../../core/services/otp_service.dart';
import 'password_captcha_screen.dart';
import 'whatsapp_otp_screen.dart';

/// Country code data model for mobile input
class CountryCodeItem {
  final String code;
  final String name;
  final String flag;

  const CountryCodeItem({
    required this.code,
    required this.name,
    required this.flag,
  });
}

const List<CountryCodeItem> kDefaultCountryCodes = [
  CountryCodeItem(code: '+91', name: 'India', flag: '🇮🇳'),
  CountryCodeItem(code: '+1', name: 'United States', flag: '🇺🇸'),
  CountryCodeItem(code: '+44', name: 'United Kingdom', flag: '🇬🇧'),
  CountryCodeItem(code: '+65', name: 'Singapore', flag: '🇸🇬'),
  CountryCodeItem(code: '+971', name: 'United Arab Emirates', flag: '🇦🇪'),
  CountryCodeItem(code: '+49', name: 'Germany', flag: '🇩🇪'),
  CountryCodeItem(code: '+61', name: 'Australia', flag: '🇦🇺'),
  CountryCodeItem(code: '+81', name: 'Japan', flag: '🇯🇵'),
  CountryCodeItem(code: '+33', name: 'France', flag: '🇫🇷'),
];

/// Screen 2 of 4: Email or Mobile Number Authentication Screen
class IdentifierScreen extends StatefulWidget {
  final String? initialIdentifier;

  const IdentifierScreen({
    super.key,
    this.initialIdentifier,
  });

  @override
  State<IdentifierScreen> createState() => _IdentifierScreenState();
}

class _IdentifierScreenState extends State<IdentifierScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _identifierController;

  bool _isEmailMode = false;
  CountryCodeItem _selectedCountry = kDefaultCountryCodes[0]; // +91 India

  @override
  void initState() {
    super.initState();
    final initial = widget.initialIdentifier ?? '4995251182';
    _identifierController = TextEditingController(text: initial);
    if (initial.contains('@')) {
      _isEmailMode = true;
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    super.dispose();
  }

  bool _isLoading = false;

  void _proceedToPassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final rawText = _identifierController.text.trim();
    final fullIdentifier = (!_isEmailMode && !rawText.startsWith('+'))
        ? '${_selectedCountry.code} $rawText'
        : rawText;

    if (_isEmailMode) {
      _navigateToPassword(fullIdentifier, rawText);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Check user existence using SVA-Business check-phone API
      final userExists = await AuthApiService.checkUserExists(rawText);

      if (!mounted) return;

      if (userExists == false) {
        // New user detected -> Navigate to WhatsApp OTP flow directly!
        await _sendWhatsAppOtpDirect();
      } else {
        // Existing user (or null/fallback) -> Proceed to password verification
        _navigateToPassword(fullIdentifier, rawText);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _navigateToPassword(String fullIdentifier, String rawText) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            PasswordCaptchaScreen(
          identifier: fullIdentifier,
          rawIdentifier: rawText,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;
          final tween =
              Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );
  }

  Future<void> _sendWhatsAppOtpDirect() async {
    if (!_formKey.currentState!.validate()) return;

    final rawText = _identifierController.text.trim();
    final fullIdentifier = (!_isEmailMode && !rawText.startsWith('+'))
        ? '${_selectedCountry.code} $rawText'
        : rawText;

    setState(() {
      _isLoading = true;
    });

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF25D366),
          content: Text("Sending 4-digit OTP to your WhatsApp..."),
          duration: Duration(milliseconds: 1200),
        ),
      );

      final res = await OtpService().sendOtp(
        mobileNumber: rawText,
        flowType: "WHATSAPP",
      );

      if (!mounted) return;

      final verificationId = res["verificationId"]?.toString() ?? "";

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WhatsappOtpScreen(
            phoneNumber: fullIdentifier,
            verificationId: verificationId,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text("Failed to send WhatsApp OTP: $e"),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showCountryCodePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.55,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: AppColors.border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 30,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Select Country Code',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: kDefaultCountryCodes.length,
                  separatorBuilder: (context, index) =>
                      Divider(color: AppColors.border.withValues(alpha: 0.5), height: 1),
                  itemBuilder: (context, index) {
                    final item = kDefaultCountryCodes[index];
                    final isSelected = item.code == _selectedCountry.code;

                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      leading: Text(
                        item.flag,
                        style: const TextStyle(fontSize: 24),
                      ),
                      title: Text(
                        item.name,
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.primaryLight
                              : AppColors.textPrimary,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      trailing: Text(
                        item.code,
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.primaryLight
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          fontFamily: 'monospace',
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedCountry = item;
                        });
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight - 16),
                child: IntrinsicHeight(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Step Progress Header (Step 2 of 4)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color:
                                        AppColors.primaryLight.withValues(alpha: 0.3)),
                              ),
                              child: const Text(
                                'STEP 2 OF 3',
                                style: TextStyle(
                                  color: AppColors.primaryLight,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            const Row(
                              children: [
                                Icon(Icons.lock_person_outlined,
                                    size: 14, color: AppColors.textMuted),
                                SizedBox(width: 4),
                                Text(
                                  'IDENTITY VERIFICATION',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Linear Progress Indicator (66%)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: const LinearProgressIndicator(
                            value: 0.66,
                            backgroundColor: AppColors.surface,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(AppColors.primary),
                            minHeight: 4,
                          ),
                        ),

                        const SizedBox(height: 28),

                        // App Logo & Branding Header
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer Glowing Ring
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  border: Border.all(
                                    color: AppColors.primaryLight
                                        .withValues(alpha: 0.25),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              // Inner Shield Crest
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF1E3A8A),
                                      Color(0xFF2563EB),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          AppColors.primary.withValues(alpha: 0.45),
                                      blurRadius: 20,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.shield_rounded,
                                  color: Colors.white,
                                  size: 36,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        // Headings
                        const Text(
                          "Let's Secure Your Account",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Enter your email address or mobile number to continue.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Mode Selector Tabs (Mobile Number vs Email Address)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _isEmailMode = false;
                                      if (_identifierController.text.contains('@')) {
                                        _identifierController.text = '4995251182';
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: !_isEmailMode
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: !_isEmailMode
                                          ? [
                                              BoxShadow(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.4),
                                                blurRadius: 10,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.phone_iphone_rounded,
                                          size: 16,
                                          color: !_isEmailMode
                                              ? Colors.white
                                              : AppColors.textMuted,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Mobile Number',
                                          style: TextStyle(
                                            color: !_isEmailMode
                                                ? Colors.white
                                                : AppColors.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _isEmailMode = true;
                                      if (!_identifierController.text.contains('@')) {
                                        _identifierController.text =
                                            'user@securecorp.com';
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _isEmailMode
                                          ? AppColors.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: _isEmailMode
                                          ? [
                                              BoxShadow(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.4),
                                                blurRadius: 10,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.email_outlined,
                                          size: 16,
                                          color: _isEmailMode
                                              ? Colors.white
                                              : AppColors.textMuted,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Email Address',
                                          style: TextStyle(
                                            color: _isEmailMode
                                                ? Colors.white
                                                : AppColors.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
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

                        const SizedBox(height: 20),

                        // Input Card with Country Code Selector
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.border,
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isEmailMode
                                    ? 'Email Address'
                                    : 'Mobile Number or User ID',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),

                              // Text Form Field with Country Code Prefix
                              TextFormField(
                                controller: _identifierController,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.4,
                                ),
                                keyboardType: _isEmailMode
                                    ? TextInputType.emailAddress
                                    : TextInputType.phone,
                                decoration: InputDecoration(
                                  hintText: _isEmailMode
                                      ? 'e.g. name@company.com'
                                      : 'e.g. 4995251182 or 9876543210',
                                  hintStyle: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 13,
                                  ),
                                  prefixIcon: _isEmailMode
                                      ? const Icon(
                                          Icons.mail_outline_rounded,
                                          color: AppColors.primaryLight,
                                          size: 20,
                                        )
                                      : InkWell(
                                          onTap: _showCountryCodePicker,
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  _selectedCountry.flag,
                                                  style: const TextStyle(
                                                      fontSize: 18),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _selectedCountry.code,
                                                  style: const TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                                const Icon(
                                                  Icons.arrow_drop_down_rounded,
                                                  color: AppColors.textMuted,
                                                  size: 20,
                                                ),
                                                Container(
                                                  height: 20,
                                                  width: 1,
                                                  color: AppColors.border,
                                                  margin: const EdgeInsets.only(
                                                      left: 4, right: 6),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                  suffixIcon: _identifierController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear_rounded,
                                              color: AppColors.textMuted, size: 18),
                                          onPressed: () {
                                            setState(() {
                                              _identifierController.clear();
                                            });
                                          },
                                        )
                                      : null,
                                  filled: true,
                                  fillColor: AppColors.surfaceElevated,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 16),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide:
                                        const BorderSide(color: AppColors.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide:
                                        const BorderSide(color: AppColors.border),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(
                                        color: AppColors.primaryLight, width: 1.8),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return _isEmailMode
                                        ? 'Please enter your corporate email address'
                                        : 'Please enter your mobile number or User ID';
                                  }

                                  final trimmed = value.trim();

                                  if (_isEmailMode) {
                                    final emailRegex = RegExp(
                                        r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                                    if (!emailRegex.hasMatch(trimmed)) {
                                      return 'Please enter a valid email address';
                                    }
                                  } else {
                                    // Digits or standard ID validation
                                    final cleaned =
                                        trimmed.replaceAll(RegExp(r'[\s\-]'), '');
                                    if (cleaned.length < 4 || cleaned.length > 15) {
                                      return 'Enter a valid mobile number (8-15 digits)';
                                    }
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),

                        const Spacer(),
                        const SizedBox(height: 20),

                        // WhatsApp OTP Login Button (Green)
                        if (!_isEmailMode) ...[
                          ElevatedButton.icon(
                            onPressed: _isLoading ? null : _sendWhatsAppOtpDirect,
                            icon: const Icon(
                              Icons.chat_bubble_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            label: const Text(
                              'LOGIN VIA WHATSAPP OTP',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 2,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Continue Button
                        ElevatedButton(
                          onPressed: _isLoading ? null : _proceedToPassword,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                            shadowColor: AppColors.primary.withValues(alpha: 0.5),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'CONTINUE TO PASSWORD',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_rounded, size: 20),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
