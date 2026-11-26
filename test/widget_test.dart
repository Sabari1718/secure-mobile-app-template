import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secure_mobile_app_template/features/location/presentation/providers/location_provider.dart';
import 'package:secure_mobile_app_template/features/location/presentation/screens/location_screen.dart';
import 'location_module_test.dart';

void main() {
  testWidgets('LocationScreen renders security header and action button', (WidgetTester tester) async {
    final mockRepo = MockLocationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationRepositoryProvider.overrideWithValue(mockRepo),
        ],
        child: const MaterialApp(
          home: LocationScreen(),
        ),
      ),
    );

    // Initial pump
    await tester.pump();

    // Verify key UI elements render
    expect(find.text('SECURE GATEWAY'), findsOneWidget);
    expect(find.text('Environment Compliance'), findsOneWidget);
    expect(find.text('GPS Hardware / Location Services'), findsOneWidget);
    expect(find.text('Operating System Permission'), findsOneWidget);

    // Pump to settle async initialization
    await tester.pumpAndSettle();
  });
}
