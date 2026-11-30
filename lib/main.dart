import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_colors.dart';
import 'core/services/device_info_service.dart';
import 'features/auth/presentation/screens/location_onboarding_screen.dart';
import 'features/auth/presentation/widgets/network_perimeter_guard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Pre-cache hardware device identifier asynchronously
  DeviceInfoService.getDeviceIdentifier().ignore();

  // Set system UI overlay style to complement banking dark theme
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    const ProviderScope(
      child: SecureApp(),
    ),
  );
}

class SecureApp extends StatelessWidget {
  const SecureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Secure Mobile APP Template',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          secondary: AppColors.primaryLight,
          surface: AppColors.surface,
          error: AppColors.error,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          elevation: 0,
        ),
      ),
      builder: (context, child) {
        return NetworkPerimeterGuard(child: child ?? const SizedBox.shrink());
      },
      home: const LocationOnboardingScreen(),
    );
  }
}
