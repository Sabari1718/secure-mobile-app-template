import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:secure_mobile_app_template/core/services/device_info_service.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/screens/captcha_verification_page.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/screens/location_onboarding_screen.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/screens/login_page.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/screens/password_page.dart';
import 'package:secure_mobile_app_template/features/auth/presentation/screens/registration/reg_mobile_screen.dart';
import 'package:secure_mobile_app_template/features/home/presentation/screens/home_dashboard_screen.dart';
import 'package:secure_mobile_app_template/features/location/presentation/providers/location_provider.dart';
import 'location_module_test.dart';

void main() {
  testWidgets('Redesigned LocationOnboardingScreen renders banking header, heading and Enable Location button', (WidgetTester tester) async {
    final mockRepo = MockLocationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationRepositoryProvider.overrideWithValue(mockRepo),
        ],
        child: const MaterialApp(
          home: LocationOnboardingScreen(),
        ),
      ),
    );

    await tester.pump();

    // Verify key redesigned elements
    expect(find.text('SECURE ENVIRONMENT TELEMETRY'), findsOneWidget);
    expect(find.text('Enable Your Location'), findsOneWidget);
    expect(find.text('Secure your experience with location-based verification.'), findsOneWidget);
    expect(find.text('Enable Location'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Redesigned LoginPage renders minimal banking identification interface', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LoginPage(),
      ),
    );

    await tester.pump();

    expect(find.text('Secure App Access'), findsOneWidget);
    expect(find.text('IDENTIFIER'), findsOneWidget);
    expect(find.text('Authenticate Account'), findsOneWidget);
  });

  testWidgets('Redesigned PasswordPage renders personalized identifier and password input', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PasswordPage(identifier: '4282284422'),
      ),
    );

    await tester.pump();

    expect(find.text('Enter Password'), findsOneWidget);
    expect(find.text('4282284422'), findsOneWidget);
    expect(find.text('SECURITY CREDENTIAL'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Authenticate Session'), findsOneWidget);
  });

  testWidgets('Redesigned CaptchaVerificationPage renders 3x3 security challenge grid', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: CaptchaVerificationPage(
            identifier: '4282284422',
            password: 'Password123!',
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Secret Image'), findsOneWidget);
  });

  testWidgets('Redesigned RegMobileScreen renders country code +91 and mobile input', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RegMobileScreen(),
      ),
    );

    await tester.pump();

    expect(find.text('Mobile Verification'), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Request WhatsApp OTP'), findsOneWidget);
  });

  testWidgets('HomeDashboardScreen remains intact and renders cybersecurity overview', (WidgetTester tester) async {
    final mockRepo = MockLocationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationRepositoryProvider.overrideWithValue(mockRepo),
        ],
        child: const MaterialApp(
          home: HomeDashboardScreen(userIdentifier: '4282284422'),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('SECURE MOBILE GATEWAY'), findsOneWidget);
    expect(find.text('Your Device is Protected'), findsOneWidget);
    expect(find.text('Location Telemetry'), findsOneWidget);
    expect(find.text('Hardware Security Enclave'), findsOneWidget);
  });

  test('Device Hardware Binding: strictly enforces 1 user per mobile device', () async {
    SharedPreferences.setMockInitialValues({});

    // 1. Fresh device is not bound to anyone
    expect(await DeviceInfoService.isDeviceBoundToAnotherUser('8012107626'), isFalse);

    // 2. First user binds to this mobile
    await DeviceInfoService.bindDeviceToUser(
      identifier: '8012107626',
      tenDigitUserId: '4282284422',
    );

    // 3. Same user (by phone or by 10-digit ID) is allowed
    expect(await DeviceInfoService.isDeviceBoundToAnotherUser('8012107626'), isFalse);
    expect(await DeviceInfoService.isDeviceBoundToAnotherUser('4282284422'), isFalse);

    // 4. Any other user is strictly DENIED
    expect(await DeviceInfoService.isDeviceBoundToAnotherUser('9047305252'), isTrue);
    expect(await DeviceInfoService.isDeviceBoundToAnotherUser('otheruser@gmail.com'), isTrue);
  });
}
