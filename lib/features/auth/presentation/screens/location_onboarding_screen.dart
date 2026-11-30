import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:secure_mobile_app_template/features/location/domain/location_repository.dart';
import 'package:secure_mobile_app_template/features/location/presentation/providers/location_provider.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/auth_page_route.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/widgets/premium_button.dart';
import 'login_page.dart';

/// Ultra-Premium Banking-Grade Location Authorization Screen
class LocationOnboardingScreen extends ConsumerStatefulWidget {
  const LocationOnboardingScreen({super.key});

  @override
  ConsumerState<LocationOnboardingScreen> createState() =>
      _LocationOnboardingScreenState();
}

class _LocationOnboardingScreenState
    extends ConsumerState<LocationOnboardingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _hasAutoNavigated = false;
  Timer? _fastStatusPollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _pulseAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );

    // Initial check on app launch
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndAutoNavigate(forceCheck: true);
    });

    // High-frequency polling (every 600ms) to INSTANTLY detect when GPS is toggled
    // either via notification shade, dialog, or system settings
    _fastStatusPollTimer = Timer.periodic(const Duration(milliseconds: 600), (_) {
      if (mounted && !_hasAutoNavigated) {
        _checkHardwareAndPermissionDirect();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_hasAutoNavigated && mounted) {
      // Re-evaluate immediately when user returns from settings or dialog
      _checkAndAutoNavigate(forceCheck: true);
      _checkHardwareAndPermissionDirect();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fastStatusPollTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _navigateToLogin() {
    if (_hasAutoNavigated || !mounted) return;
    _hasAutoNavigated = true;
    _fastStatusPollTimer?.cancel();

    Navigator.of(context).pushReplacement(
      AuthPageRoute(page: const LoginPage()),
    );
  }

  Future<void> _checkHardwareAndPermissionDirect() async {
    if (_hasAutoNavigated || !mounted) return;
    try {
      final repo = ref.read(locationRepositoryProvider);
      final isGpsOn = await repo.isLocationServiceEnabled();
      if (!isGpsOn || !mounted || _hasAutoNavigated) return;

      final perm = await repo.checkPermission();
      if (perm == LocationPermissionStatus.granted && mounted && !_hasAutoNavigated) {
        _navigateToLogin();
      }
    } catch (_) {}
  }

  Future<void> _checkAndAutoNavigate({bool forceCheck = false}) async {
    if (!mounted || _hasAutoNavigated) return;

    if (forceCheck) {
      await ref.read(locationNotifierProvider.notifier).checkInitialStatus();
      if (!mounted || _hasAutoNavigated) return;
    }

    final state = ref.read(locationNotifierProvider);
    if (state.isPermissionGranted && !state.isGpsDisabled) {
      _navigateToLogin();
    }
  }

  Future<void> _handleEnableLocation() async {
    if (_hasAutoNavigated) return;
    final notifier = ref.read(locationNotifierProvider.notifier);
    final locationState = ref.read(locationNotifierProvider);

    if (locationState.isGpsDisabled) {
      await notifier.openLocationSettings();
      return;
    }

    if (locationState.isPermissionPermanentlyDenied) {
      await notifier.openAppSettings();
      return;
    }

    await notifier.requestPermission();

    if (!mounted || _hasAutoNavigated) return;
    await _checkAndAutoNavigate(forceCheck: true);
    _checkHardwareAndPermissionDirect();
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(locationNotifierProvider);

    // Auto-navigate as soon as Riverpod receives granted status
    ref.listen(locationNotifierProvider, (previous, next) {
      if (next.isPermissionGranted && !next.isGpsDisabled && !_hasAutoNavigated && mounted) {
        _hasAutoNavigated = true;
        Navigator.of(context).pushReplacement(
          AuthPageRoute(page: const LoginPage()),
        );
      }
    });

    final bool isGpsDisabled = locationState.isGpsDisabled;
    final bool isPermanentlyDenied = locationState.isPermissionPermanentlyDenied;
    final bool isLoading = locationState.isLoadingLocation || locationState.isGpsChecking;

    return Scaffold(
      backgroundColor: const Color(0xFF080C16),
      body: Stack(
        children: [
          // Ambient Midnight Radial Gradient
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.4),
                  radius: 1.2,
                  colors: [
                    Color(0xFF0F1E36),
                    Color(0xFF0B1120),
                    Color(0xFF080C16),
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),

          // Geometric Subtle Map Lines (Vector / Custom Painted)
          Positioned.fill(
            child: CustomPaint(
              painter: _SubtleMapGridPainter(),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                children: [
                  // Top Minimal Security Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          size: 14,
                          color: Color(0xFF3B82F6),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'SECURE ENVIRONMENT TELEMETRY',
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Central Glowing Location Emblem
                  Center(
                    child: SizedBox(
                      width: 180,
                      height: 180,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer ambient pulse ring
                          AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) {
                              return Transform.scale(
                                scale: _pulseAnimation.value,
                                child: Container(
                                  width: 160,
                                  height: 160,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF3B82F6).withValues(alpha: 0.25),
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF2563EB).withValues(alpha: 0.18),
                                        blurRadius: 40,
                                        spreadRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),

                          // Inner Solid Core
                          Container(
                            width: 90,
                            height: 90,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF2563EB).withValues(alpha: 0.4),
                                  blurRadius: 24,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.near_me_rounded,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),

                  // Required Heading & Description
                  const Text(
                    'Enable Your Location',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFF8FAFC),
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Secure your experience with location-based verification.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                    ),
                  ),

                  const Spacer(),

                  // Permission error / settings hint banner
                  if (isPermanentlyDenied) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7F1D1D).withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.settings_outlined, color: Color(0xFFEF4444), size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Location access is blocked. Tap below to enable in Settings.',
                              style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (isGpsDisabled) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF78350F).withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.location_off_rounded, color: Color(0xFFF59E0B), size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Device GPS is turned off. Please enable GPS to proceed.',
                              style: TextStyle(color: Color(0xFFFDE68A), fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Primary Button
                  PremiumButton(
                    text: isPermanentlyDenied
                        ? 'Open Settings'
                        : (isGpsDisabled ? 'Enable Device GPS' : 'Enable Location'),
                    icon: Icons.arrow_forward_rounded,
                    isLoading: isLoading,
                    onPressed: _handleEnableLocation,
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle geometric banking coordinate lines painter
class _SubtleMapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1E293B).withValues(alpha: 0.4)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const double step = 60.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
