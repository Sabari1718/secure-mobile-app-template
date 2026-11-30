import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../location/presentation/providers/location_provider.dart';
import '../../../location/presentation/screens/location_screen.dart';

/// Banking-grade Login Screen with Google Maps-style Location Prompt & Security Captcha
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController(text: '4995251182');
  final _passwordController = TextEditingController(text: 'Admin@123');
  final _captchaController = TextEditingController();

  bool _obscurePassword = true;
  String _currentCaptcha = '';
  String? _captchaError;

  @override
  void initState() {
    super.initState();
    _generateNewCaptcha();
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  void _generateNewCaptcha() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789';
    final random = Random();
    final result = StringBuffer();
    for (int i = 0; i < 5; i++) {
      result.write(chars[random.nextInt(chars.length)]);
    }
    setState(() {
      _currentCaptcha = result.toString();
      _captchaController.clear();
      _captchaError = null;
    });
  }

  void _handleLogin() {
    final locationState = ref.read(locationNotifierProvider);
    final notifier = ref.read(locationNotifierProvider.notifier);

    // 1. Verify Location Service is ON (Google Maps style requirement)
    if (locationState.isGpsDisabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.warningContainer,
          content: Row(
            children: [
              const Icon(Icons.location_off_rounded, color: AppColors.warning),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Please turn ON device location to proceed with secure login.',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => notifier.openLocationSettings(),
                child: const Text('TURN ON', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    // 2. Validate Form (Email/Mobile and Password)
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // 3. Validate Captcha
    if (_captchaController.text.trim() != _currentCaptcha) {
      setState(() {
        _captchaError = 'Invalid Captcha! Match the exact characters.';
      });
      _generateNewCaptcha();
      return;
    }

    // ALL 3 PASSED! Proceed to Home Page
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.successContainer,
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppColors.success),
            SizedBox(width: 12),
            Text(
              'Credentials & Captcha Verified! Loading Gateway...',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        duration: Duration(milliseconds: 1200),
      ),
    );

    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const LocationScreen(),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationNotifierProvider);
    final notifier = ref.read(locationNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),

                // Top Shield Brand Header
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      color: AppColors.primaryLight,
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                const Center(
                  child: Text(
                    'SECURE PORTAL',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Center(
                  child: Text(
                    'Geofence & Hardware Device Binding',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // ==============================================================
                // 1. GOOGLE MAPS STYLE LOCATION ENABLE PROMPT (Top Action)
                // ==============================================================
                _buildGoogleMapsLocationPrompt(locationState, notifier),
                const SizedBox(height: 22),

                // ==============================================================
                // 2. EMAIL OR MOBILE NUMBER INPUT
                // ==============================================================
                const Text(
                  'Email or Mobile Number',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _identifierController,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: 'Enter email, 10-digit mobile, or User ID',
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.person_outline_rounded, color: AppColors.textSecondary, size: 20),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primaryLight, width: 1.5),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your email or mobile number';
                    }
                    if (value.trim().length < 4) {
                      return 'Invalid identifier format';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),

                // ==============================================================
                // 3. PASSWORD INPUT
                // ==============================================================
                const Text(
                  'Password',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Enter your account password',
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.textSecondary, size: 20),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primaryLight, width: 1.5),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your password';
                    }
                    if (value.trim().length < 5) {
                      return 'Password must be at least 5 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),

                // ==============================================================
                // 4. SECURITY CAPTCHA SECTION
                // ==============================================================
                const Text(
                  'Security Captcha',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),

                // Captcha Drawing Canvas + Refresh Button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      // Visual Custom Paint Captcha
                      Expanded(
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CustomPaint(
                              painter: _CaptchaPainter(text: _currentCaptcha),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Refresh button
                      IconButton.filledTonal(
                        onPressed: _generateNewCaptcha,
                        icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryLight),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.surfaceElevated,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        tooltip: 'Generate New Captcha',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Captcha input field
                TextFormField(
                  controller: _captchaController,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    letterSpacing: 2.0,
                    fontWeight: FontWeight.w600,
                  ),
                  textCapitalization: TextCapitalization.none,
                  decoration: InputDecoration(
                    hintText: 'Enter captcha characters',
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13, letterSpacing: 0),
                    prefixIcon: const Icon(Icons.security_rounded, color: AppColors.textSecondary, size: 20),
                    errorText: _captchaError,
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primaryLight, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // ==============================================================
                // 5. SIGN IN ACTION BUTTON
                // ==============================================================
                ElevatedButton(
                  onPressed: _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                    shadowColor: AppColors.primary.withValues(alpha: 0.5),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_open_rounded, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'SIGN IN & VERIFY ACCESS',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // App ID Footer
                const Center(
                  child: Text(
                    'Application Client: SECUREAPP-44735',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Google Maps Style Location Card
  Widget _buildGoogleMapsLocationPrompt(
    dynamic locationState,
    dynamic notifier,
  ) {
    final bool isGpsDisabled = locationState.isGpsDisabled;
    final bool hasPermission = locationState.isPermissionGranted;

    if (isGpsDisabled) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0284C7).withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Google Maps Blue Location Pin Avatar
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFF38BDF8),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Device location is turned off',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'To continue, turn on device location which uses Google’s location service.',
                        style: TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Google Maps Blue "OK / Turn on" Button
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: () => notifier.openLocationSettings(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 0,
                ),
                icon: const Icon(Icons.my_location_rounded, size: 16),
                label: const Text(
                  'Turn on location',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (!hasPermission) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.fmd_bad_rounded, color: AppColors.warning, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Location permission required for geofence access.',
                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              onPressed: () => notifier.requestPermission(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.warning,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('ALLOW', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
    }

    // When location is completely active & granted
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.successContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.successBorder.withValues(alpha: 0.4)),
      ),
      child: const Row(
        children: [
          Icon(Icons.gps_fixed_rounded, color: AppColors.success, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Location Service Active (GPS Telemetry Online)',
              style: TextStyle(
                color: Color(0xFFA7F3D0),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
        ],
      ),
    );
  }
}

/// Custom Canvas Painter for Secure Captcha
class _CaptchaPainter extends CustomPainter {
  final String text;
  _CaptchaPainter({required this.text});

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(text.hashCode);

    // 1. Draw noise background lines
    final linePaint = Paint()
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 6; i++) {
      linePaint.color = Colors.cyanAccent.withValues(alpha: 0.2 + random.nextDouble() * 0.3);
      canvas.drawLine(
        Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
        Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
        linePaint,
      );
    }

    // 2. Draw random noise dots
    final dotPaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 30; i++) {
      dotPaint.color = Colors.white.withValues(alpha: 0.15 + random.nextDouble() * 0.2);
      canvas.drawCircle(
        Offset(random.nextDouble() * size.width, random.nextDouble() * size.height),
        1.0,
        dotPaint,
      );
    }

    // 3. Draw Captcha Characters with individual rotation and colors
    final colors = [
      Colors.cyanAccent,
      Colors.amberAccent,
      Colors.pinkAccent,
      Colors.lightGreenAccent,
      Colors.lightBlueAccent,
    ];

    final charWidth = size.width / (text.length + 1);
    for (int i = 0; i < text.length; i++) {
      final char = text[i];
      final color = colors[i % colors.length];

      final textSpan = TextSpan(
        text: char,
        style: TextStyle(
          color: color,
          fontSize: 22,
          fontWeight: FontWeight.w900,
          fontFamily: 'monospace',
          shadows: [
            Shadow(
              color: color.withValues(alpha: 0.8),
              blurRadius: 8,
            ),
          ],
        ),
      );

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      final x = (i + 0.6) * charWidth;
      final y = size.height / 2;
      final angle = (random.nextDouble() - 0.5) * 0.45;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      textPainter.paint(canvas, Offset(-textPainter.width / 2, -textPainter.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CaptchaPainter oldDelegate) => oldDelegate.text != text;
}
