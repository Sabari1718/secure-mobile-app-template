import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/auth_api_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/captcha_service.dart';
import '../../../../core/services/device_info_service.dart';
import '../../../../core/services/user_id_service.dart';
import '../../../home/presentation/screens/home_dashboard_screen.dart';
import '../../../location/presentation/providers/location_provider.dart';

class CaptchaSetupPage extends ConsumerStatefulWidget {
  final String identifier;
  final String password;
  final String name;
  final String address;
  final String phoneNumber;
  final String email;

  const CaptchaSetupPage({
    super.key,
    required this.identifier,
    required this.password,
    this.name = 'User',
    this.address = 'Office Perimeter',
    this.phoneNumber = '',
    this.email = '',
  });

  @override
  ConsumerState<CaptchaSetupPage> createState() => _CaptchaSetupPageState();
}

class _CaptchaSetupPageState extends ConsumerState<CaptchaSetupPage> {
  final CaptchaService _captchaService = CaptchaService();
  bool _isLoading = true;
  bool _isSaving = false;
  List<CaptchaCategory> _categories = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final categories = await _captchaService.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = "Failed to load security images: $e";
      });
    }
  }

  Future<void> _showConfirmationModal(CaptchaCategory category) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: const Color(0xFF10193E),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(
                  color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Set \"${category.categoryName}\" as Secret Image",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "You will pick this image category whenever you log in from an authorized device.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.network(
                      category.image,
                      height: 180,
                      width: 180,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 180,
                        width: 180,
                        color: Colors.white10,
                        child: const Icon(Icons.broken_image, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00E5FF), Color(0xFF7000FF)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _isSaving
                          ? null
                          : () async {
                              setSheetState(() => _isSaving = true);
                              setState(() => _isSaving = true);
                              Navigator.pop(sheetContext);
                              await _performRegistration(category);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              "Create Account & Login",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _performRegistration(CaptchaCategory category) async {
    try {
      final phone = widget.phoneNumber.isNotEmpty
          ? widget.phoneNumber
          : (!widget.identifier.contains('@') ? widget.identifier : '');
      final email = widget.email.isNotEmpty
          ? widget.email
          : (widget.identifier.contains('@') ? widget.identifier : '');

      await AuthService().register(
        phoneNumber: phone,
        email: email,
        password: widget.password,
        address: widget.address,
        userName: widget.name,
        captchaImage: category.image,
        captchaImageId: category.id,
      );

      final locationState = ref.read(locationNotifierProvider);
      final mobileId = await DeviceInfoService.getDeviceIdentifier();

      final tenDigitUserId = await UserIdService.get10DigitUserId(widget.identifier);

      // Permanently bind this mobile device hardware to this user
      await DeviceInfoService.bindDeviceToUser(
        identifier: widget.identifier,
        tenDigitUserId: tenDigitUserId,
      );

      // Trigger Gateway Login webhook & sync with Srivagroups portal
      await AuthApiService.triggerGatewayLogin(
        userId: tenDigitUserId,
        mobileId: mobileId,
        latitude: locationState.location?.latitude ?? 11.0168,
        longitude: locationState.location?.longitude ?? 76.9558,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF22C55E),
          content: Text("Registration Successful! Security Token Generated."),
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => HomeDashboardScreen(
            userIdentifier: tenDigitUserId,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text("Registration Notice: $e"),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color cyanColor = Color(0xFF00E5FF);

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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Column(
                  children: [
                    const Text(
                      'Choose Your Secret Image',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Select one security image category to protect your account',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(cyanColor),
                        ),
                      )
                    : _errorMessage != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.redAccent),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _loadCategories,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: GridView.builder(
                              physics: const BouncingScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.85,
                              ),
                              itemCount: _categories.length,
                              itemBuilder: (context, index) {
                                final cat = _categories[index];
                                return GestureDetector(
                                  onTap: () => _showConfirmationModal(cat),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.12),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: const BorderRadius.vertical(
                                              top: Radius.circular(16),
                                            ),
                                            child: Image.network(
                                              cat.image,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder: (c, e, s) =>
                                                  Container(
                                                color: Colors.white10,
                                                child: const Icon(Icons.image,
                                                    color: Colors.white30),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 8, horizontal: 4),
                                          child: Text(
                                            cat.categoryName,
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
