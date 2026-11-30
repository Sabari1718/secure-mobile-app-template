import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../home/presentation/screens/home_dashboard_screen.dart';

/// Photo types available for the 9-photo Captcha challenge
enum CaptchaPhotoType {
  trafficLight,
  car,
  bicycle,
  fireHydrant,
  crosswalk,
  tree,
  building,
}

/// A single photo item in the 3x3 grid
class CaptchaPhotoItem {
  final int index;
  final CaptchaPhotoType type;
  final String label;

  const CaptchaPhotoItem({
    required this.index,
    required this.type,
    required this.label,
  });
}

/// Screen 3 of 4: Password & 3x3 Image Captcha Verification Screen
class PasswordCaptchaScreen extends StatefulWidget {
  final String identifier;
  final String? rawIdentifier;

  const PasswordCaptchaScreen({
    super.key,
    required this.identifier,
    this.rawIdentifier,
  });

  @override
  State<PasswordCaptchaScreen> createState() => _PasswordCaptchaScreenState();
}

class _PasswordCaptchaScreenState extends State<PasswordCaptchaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController(text: 'Admin@123');

  bool _obscurePassword = true;

  // 9-Photo Captcha State
  late CaptchaPhotoType _targetType;
  late String _targetTitle;
  late List<CaptchaPhotoItem> _photoTiles;
  final Set<int> _selectedIndices = {};
  String? _captchaError;
  bool _isSuccess = false;

  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _generatePhotoCaptcha();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _generatePhotoCaptcha() {
    final availableTargets = [
      {'type': CaptchaPhotoType.trafficLight, 'title': 'traffic lights'},
      {'type': CaptchaPhotoType.car, 'title': 'cars / vehicles'},
      {'type': CaptchaPhotoType.fireHydrant, 'title': 'fire hydrants'},
      {'type': CaptchaPhotoType.bicycle, 'title': 'bicycles'},
      {'type': CaptchaPhotoType.crosswalk, 'title': 'crosswalks'},
    ];

    final chosen = availableTargets[_random.nextInt(availableTargets.length)];
    _targetType = chosen['type'] as CaptchaPhotoType;
    _targetTitle = chosen['title'] as String;

    final otherTypes = CaptchaPhotoType.values
        .where((t) => t != _targetType)
        .toList();

    // 3 or 4 tiles will match the target challenge
    final targetCount = 3 + _random.nextInt(2);
    final allIndices = List.generate(9, (i) => i)..shuffle(_random);
    final targetIndices = allIndices.take(targetCount).toSet();

    final List<CaptchaPhotoItem> tiles = [];
    for (int i = 0; i < 9; i++) {
      if (targetIndices.contains(i)) {
        tiles.add(
          CaptchaPhotoItem(index: i, type: _targetType, label: _targetTitle),
        );
      } else {
        final distractor = otherTypes[_random.nextInt(otherTypes.length)];
        tiles.add(
          CaptchaPhotoItem(index: i, type: distractor, label: distractor.name),
        );
      }
    }

    setState(() {
      _photoTiles = tiles;
      _selectedIndices.clear();
      _captchaError = null;
    });
  }

  void _togglePhotoSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
      _captchaError = null;
    });
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.lock_reset_rounded,
                color: AppColors.primaryLight,
                size: 24,
              ),
              SizedBox(width: 10),
              Text(
                'Password Reset',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Text(
            'For this enterprise security demo, your authenticated test password is:\n\nAdmin@123\n\nEnter this password above to complete verification.',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                _passwordController.text = 'Admin@123';
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('AUTO-FILL DEMO PASSWORD'),
            ),
          ],
        );
      },
    );
  }

  void _handleFinalLogin() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedIndices.isEmpty) {
      setState(() {
        _captchaError = 'Please tap and select the photos with $_targetTitle';
      });
      return;
    }

    final targetIndices = _photoTiles
        .where((item) => item.type == _targetType)
        .map((item) => item.index)
        .toSet();

    final isCorrect =
        _selectedIndices.length == targetIndices.length &&
        _selectedIndices.every(targetIndices.contains);

    if (!isCorrect) {
      setState(() {
        _captchaError =
            'Verification failed! Please select all $_targetTitle photos.';
      });
      _generatePhotoCaptcha();
      return;
    }

    setState(() {
      _isSuccess = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.successContainer,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: const Row(
          children: [
            Icon(Icons.verified_user_rounded, color: AppColors.success),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Identity & CAPTCHA Verified! Opening Protected Dashboard...',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 1400),
      ),
    );

    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) =>
                HomeDashboardScreen(userIdentifier: widget.identifier),
          ),
          (route) => false,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step Progress Header (Step 3 of 4)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Text(
                        'STEP 3 OF 3',
                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const Row(
                      children: [
                        Icon(
                          Icons.gpp_good_outlined,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'SECURITY GATEWAY',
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
                const SizedBox(height: 10),

                // Linear Progress Indicator (100%)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(
                    value: 1.0,
                    backgroundColor: AppColors.surface,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.success,
                    ),
                    minHeight: 4,
                  ),
                ),

                const SizedBox(height: 20),

                // User Identity Header Chip
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_circle_rounded,
                          size: 18,
                          color: AppColors.primaryLight,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.identifier,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          child: const Icon(
                            Icons.edit_rounded,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Heading & Subtitle
                const Text(
                  'Verify Your Identity',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter your password and complete the security verification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 22),

                // Password Input Field
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Password',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton(
                      onPressed: _showForgotPasswordDialog,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Forgot password?',
                        style: TextStyle(
                          color: AppColors.primaryLight,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Enter your password',
                    hintStyle: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                      letterSpacing: 0,
                    ),
                    prefixIcon: const Icon(
                      Icons.lock_rounded,
                      color: AppColors.primaryLight,
                      size: 20,
                    ),
                    suffixIcon: IconButton(
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, anim) =>
                            ScaleTransition(scale: anim, child: child),
                        child: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          key: ValueKey<bool>(_obscurePassword),
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primaryLight,
                        width: 1.8,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Password is required';
                    }
                    if (value.trim().length < 4) {
                      return 'Password must be at least 4 characters';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 22),

                // 3x3 Image CAPTCHA Card
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _captchaError != null
                          ? AppColors.error
                          : AppColors.primaryLight.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Captcha Header Instruction Banner
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF1E3A8A), Color(0xFF172554)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'SELECT ALL SQUARES WITH',
                                    style: TextStyle(
                                      color: Color(0xFF93C5FD),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _targetTitle.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Click verify once none are left.',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.grid_view_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 3x3 Photo Grid (9 Photos)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 6,
                                mainAxisSpacing: 6,
                                childAspectRatio: 1.0,
                              ),
                          itemCount: 9,
                          itemBuilder: (context, index) {
                            final item = _photoTiles[index];
                            final isSelected = _selectedIndices.contains(index);

                            return InkWell(
                              onTap: () => _togglePhotoSelection(index),
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                transform: isSelected
                                    ? Matrix4.diagonal3Values(0.94, 0.94, 1.0)
                                    : Matrix4.identity(),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFF00F0FF)
                                        : Colors.white.withValues(alpha: 0.15),
                                    width: isSelected ? 3 : 1,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFF00F0FF)
                                                .withValues(alpha: 0.5),
                                            blurRadius: 10,
                                            spreadRadius: 1,
                                          ),
                                        ]
                                      : null,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // Custom Vector Canvas Image
                                    CustomPaint(
                                      painter: CaptchaPhotoPainter(item.type),
                                    ),

                                    // Selection Overlay
                                    if (isSelected)
                                      Container(
                                        color: const Color(0xFF0284C7)
                                            .withValues(alpha: 0.35),
                                      ),

                                    // Top-Right Checkmark Badge
                                    if (isSelected)
                                      Positioned(
                                        top: 5,
                                        right: 5,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF00F0FF),
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black45,
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                          child: const Icon(
                                            Icons.check_rounded,
                                            color: Colors.black,
                                            size: 13,
                                          ),
                                        ),
                                      ),

                                    // Corner Tile Number Label
                                    Positioned(
                                      bottom: 4,
                                      left: 4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.65,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          '#${index + 1}',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // CAPTCHA Footer: Refresh & Selection Counter
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          border: Border(
                            top: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    color: AppColors.primaryLight,
                                    size: 22,
                                  ),
                                  tooltip: 'Regenerate CAPTCHA challenge',
                                  onPressed: _generatePhotoCaptcha,
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.info_outline_rounded,
                                    color: AppColors.textMuted,
                                    size: 20,
                                  ),
                                  tooltip: 'CAPTCHA Info',
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor:
                                            AppColors.surfaceElevated,
                                        content: Text(
                                          'Frontend Demonstration: Select all images containing $_targetTitle.',
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '${_selectedIndices.length} Selected',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (_captchaError != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.error,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _captchaError!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 26),

                // Primary Verify & Continue Button
                ElevatedButton(
                  onPressed: _isSuccess ? null : _handleFinalLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 4,
                    shadowColor: AppColors.success.withValues(alpha: 0.5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_isSuccess)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      else ...[
                        const Text(
                          'VERIFY & CONTINUE',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom Canvas Painter that renders realistic visual photo items
class CaptchaPhotoPainter extends CustomPainter {
  final CaptchaPhotoType type;

  CaptchaPhotoPainter(this.type);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Draw Outdoor / Street Background
    final bgPaint = Paint();
    final isSky = type != CaptchaPhotoType.fireHydrant;

    final bgGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isSky
          ? [
              const Color(0xFF6BA4D9), // Sky Blue
              const Color(0xFF90BFE8), // Mid sky
              const Color(0xFF424A54), // Asphalt road
            ]
          : [
              const Color(0xFF7A889B),
              const Color(0xFF5A6675),
              const Color(0xFF38404A),
            ],
      stops: const [0.0, 0.55, 0.56],
    );

    bgPaint.shader = bgGradient.createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // 2. Draw Road Line / Sidewalk
    final roadPaint = Paint()
      ..color = const Color(0xFF2C323B)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, h * 0.55, w, h * 0.45), roadPaint);

    // 3. Draw Target Subject
    switch (type) {
      case CaptchaPhotoType.trafficLight:
        _drawTrafficLight(canvas, w, h);
        break;
      case CaptchaPhotoType.car:
        _drawCar(canvas, w, h);
        break;
      case CaptchaPhotoType.fireHydrant:
        _drawFireHydrant(canvas, w, h);
        break;
      case CaptchaPhotoType.bicycle:
        _drawBicycle(canvas, w, h);
        break;
      case CaptchaPhotoType.crosswalk:
        _drawCrosswalk(canvas, w, h);
        break;
      case CaptchaPhotoType.tree:
        _drawTree(canvas, w, h);
        break;
      case CaptchaPhotoType.building:
        _drawBuilding(canvas, w, h);
        break;
    }
  }

  void _drawTrafficLight(Canvas canvas, double w, double h) {
    // Metal pole
    final polePaint = Paint()..color = const Color(0xFF2D3136);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.46, h * 0.25, w * 0.08, h * 0.75),
      polePaint,
    );

    // Housing body
    final housingRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.35, h * 0.12, w * 0.30, h * 0.54),
      const Radius.circular(6),
    );
    final housingPaint = Paint()..color = const Color(0xFF1E2124);
    canvas.drawRRect(housingRect, housingPaint);

    // Light Hoods & Lenses
    final lights = [
      {'color': const Color(0xFFFF3B30), 'y': h * 0.21, 'on': true}, // Red
      {'color': const Color(0xFFFFCC00), 'y': h * 0.39, 'on': false}, // Yellow
      {'color': const Color(0xFF34C759), 'y': h * 0.57, 'on': false}, // Green
    ];

    for (final l in lights) {
      final y = l['y'] as double;
      final c = l['color'] as Color;
      final isOn = l['on'] as bool;

      final lensPaint = Paint()
        ..color = isOn ? c : c.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(w * 0.5, y), w * 0.08, lensPaint);

      if (isOn) {
        final glowPaint = Paint()
          ..color = c.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawCircle(Offset(w * 0.5, y), w * 0.11, glowPaint);
      }
    }
  }

  void _drawCar(Canvas canvas, double w, double h) {
    final carPaint = Paint()..color = const Color(0xFFE53935);
    final path = Path();
    path.moveTo(w * 0.12, h * 0.72);
    path.lineTo(w * 0.88, h * 0.72);
    path.lineTo(w * 0.85, h * 0.62);
    path.lineTo(w * 0.68, h * 0.60);
    path.lineTo(w * 0.56, h * 0.46);
    path.lineTo(w * 0.32, h * 0.46);
    path.lineTo(w * 0.22, h * 0.60);
    path.lineTo(w * 0.12, h * 0.64);
    path.close();
    canvas.drawPath(path, carPaint);

    final windowPaint = Paint()..color = const Color(0xFFB0BEC5);
    final winPath = Path();
    winPath.moveTo(w * 0.34, h * 0.48);
    winPath.lineTo(w * 0.54, h * 0.48);
    winPath.lineTo(w * 0.64, h * 0.58);
    winPath.lineTo(w * 0.25, h * 0.58);
    winPath.close();
    canvas.drawPath(winPath, windowPaint);

    final wheelPaint = Paint()..color = const Color(0xFF212121);
    final rimPaint = Paint()..color = const Color(0xFFEEEEEE);
    canvas.drawCircle(Offset(w * 0.28, h * 0.74), w * 0.09, wheelPaint);
    canvas.drawCircle(Offset(w * 0.28, h * 0.74), w * 0.04, rimPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.74), w * 0.09, wheelPaint);
    canvas.drawCircle(Offset(w * 0.72, h * 0.74), w * 0.04, rimPaint);

    final lightPaint = Paint()..color = const Color(0xFFFFEB3B);
    canvas.drawCircle(Offset(w * 0.84, h * 0.64), w * 0.03, lightPaint);
  }

  void _drawFireHydrant(Canvas canvas, double w, double h) {
    final curbPaint = Paint()..color = const Color(0xFF9E9E9E);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.76, w, h * 0.24), curbPaint);

    final redPaint = Paint()..color = const Color(0xFFD32F2F);
    final darkRedPaint = Paint()..color = const Color(0xFFB71C1C);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.38, h * 0.42, w * 0.24, h * 0.40),
        const Radius.circular(4),
      ),
      redPaint,
    );

    canvas.drawArc(
      Rect.fromLTWH(w * 0.35, h * 0.30, w * 0.30, h * 0.25),
      pi,
      pi,
      true,
      redPaint,
    );

    canvas.drawRect(
      Rect.fromLTWH(w * 0.45, h * 0.26, w * 0.10, h * 0.07),
      darkRedPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.26, h * 0.50, w * 0.12, h * 0.10),
      darkRedPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.62, h * 0.50, w * 0.12, h * 0.10),
      darkRedPaint,
    );

    final capPaint = Paint()..color = const Color(0xFFFFC107);
    canvas.drawCircle(Offset(w * 0.50, h * 0.55), w * 0.07, capPaint);
  }

  void _drawBicycle(Canvas canvas, double w, double h) {
    final framePaint = Paint()
      ..color = const Color(0xFF29B6F6)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final wheelPaint = Paint()
      ..color = const Color(0xFF212121)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(Offset(w * 0.26, h * 0.70), w * 0.14, wheelPaint);
    canvas.drawCircle(Offset(w * 0.74, h * 0.70), w * 0.14, wheelPaint);

    final spokePaint = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(w * 0.26, h * 0.56),
      Offset(w * 0.26, h * 0.84),
      spokePaint,
    );
    canvas.drawLine(
      Offset(w * 0.12, h * 0.70),
      Offset(w * 0.40, h * 0.70),
      spokePaint,
    );
    canvas.drawLine(
      Offset(w * 0.74, h * 0.56),
      Offset(w * 0.74, h * 0.84),
      spokePaint,
    );
    canvas.drawLine(
      Offset(w * 0.60, h * 0.70),
      Offset(w * 0.88, h * 0.70),
      spokePaint,
    );

    canvas.drawLine(
      Offset(w * 0.26, h * 0.70),
      Offset(w * 0.46, h * 0.70),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.46, h * 0.70),
      Offset(w * 0.38, h * 0.50),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.38, h * 0.50),
      Offset(w * 0.26, h * 0.70),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.46, h * 0.70),
      Offset(w * 0.66, h * 0.50),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.38, h * 0.50),
      Offset(w * 0.66, h * 0.50),
      framePaint,
    );
    canvas.drawLine(
      Offset(w * 0.66, h * 0.50),
      Offset(w * 0.74, h * 0.70),
      framePaint,
    );

    canvas.drawLine(
      Offset(w * 0.35, h * 0.48),
      Offset(w * 0.43, h * 0.48),
      framePaint..strokeWidth = 4,
    );
    canvas.drawLine(
      Offset(w * 0.64, h * 0.46),
      Offset(w * 0.70, h * 0.46),
      framePaint,
    );
  }

  void _drawCrosswalk(Canvas canvas, double w, double h) {
    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    final stripeWidth = w * 0.10;
    final spacing = w * 0.08;

    for (double x = w * 0.08; x < w * 0.95; x += (stripeWidth + spacing)) {
      canvas.drawRect(
        Rect.fromLTWH(x, h * 0.62, stripeWidth, h * 0.28),
        stripePaint,
      );
    }

    final signPole = Paint()..color = const Color(0xFF455A64);
    canvas.drawRect(Rect.fromLTWH(w * 0.12, h * 0.25, 4, h * 0.40), signPole);

    final signPaint = Paint()..color = const Color(0xFF1976D2);
    canvas.drawCircle(Offset(w * 0.14, h * 0.24), w * 0.09, signPaint);
  }

  void _drawTree(Canvas canvas, double w, double h) {
    final trunkPaint = Paint()..color = const Color(0xFF5D4037);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, h * 0.50, w * 0.12, h * 0.38),
      trunkPaint,
    );

    final leafPaint = Paint()..color = const Color(0xFF388E3C);
    final darkLeaf = Paint()..color = const Color(0xFF2E7D32);

    canvas.drawCircle(Offset(w * 0.50, h * 0.35), w * 0.26, darkLeaf);
    canvas.drawCircle(Offset(w * 0.40, h * 0.38), w * 0.20, leafPaint);
    canvas.drawCircle(Offset(w * 0.60, h * 0.38), w * 0.20, leafPaint);
  }

  void _drawBuilding(Canvas canvas, double w, double h) {
    final bldgPaint = Paint()..color = const Color(0xFF37474F);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.22, h * 0.15, w * 0.56, h * 0.70),
      bldgPaint,
    );

    final winPaint = Paint()..color = const Color(0xFFFFD54F);
    for (int r = 0; r < 5; r++) {
      for (int c = 0; c < 3; c++) {
        canvas.drawRect(
          Rect.fromLTWH(
            w * 0.30 + (c * w * 0.16),
            h * 0.22 + (r * h * 0.10),
            w * 0.08,
            h * 0.06,
          ),
          winPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CaptchaPhotoPainter oldDelegate) =>
      oldDelegate.type != type;
}
