import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../providers/location_provider.dart';
import '../providers/location_state.dart';
import '../widgets/coordinates_card.dart';
import '../widgets/gps_banner.dart';
import '../widgets/location_status_card.dart';
import '../widgets/verification_result_card.dart';

/// Banking-grade Location Permission & Verification Screen
class LocationScreen extends ConsumerWidget {
  const LocationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(locationNotifierProvider);
    final notifier = ref.read(locationNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: AppColors.shieldGold, size: 22),
            SizedBox(width: 10),
            Text(
              'SECURE GATEWAY',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Re-sync Location',
            icon: state.isBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppColors.textSecondary),
                    ),
                  )
                : const Icon(Icons.refresh_rounded, color: AppColors.textSecondary),
            onPressed: state.isBusy ? null : () => notifier.retry(),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryLight,
          backgroundColor: AppColors.surface,
          onRefresh: () async => notifier.retry(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header context
                const Text(
                  'Environment Compliance',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Regulatory banking policies require authenticated GPS location telemetry to ensure access is initiated from authorized operational zones.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),

                // GPS Hardware Warning Banner (if disabled)
                if (state.isGpsDisabled) ...[
                  GpsBanner(
                    onOpenSettings: () => notifier.openLocationSettings(),
                  ),
                  const SizedBox(height: 20),
                ],

                // Permission & Hardware Status Card
                LocationStatusCard(state: state),
                const SizedBox(height: 20),

                // Coordinates & Fresh Telemetry Card
                CoordinatesCard(
                  location: state.location,
                  isLoading: state.isLoadingLocation,
                ),
                const SizedBox(height: 20),

                // API Gateway Verification Card
                VerificationResultCard(
                  response: state.verificationResponse,
                  isVerifying: state.isVerifying,
                  errorMessage: state.apiErrorMessage,
                  onRetry: () => notifier.verifyLocation(),
                ),
                const SizedBox(height: 24),

                // Primary Action Button Area
                _buildActionButtons(context, state, notifier),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context,
    LocationState state,
    LocationNotifier notifier,
  ) {
    // 1. If GPS is completely disabled on the device
    if (state.isGpsDisabled) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: () => notifier.openLocationSettings(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.settings, size: 20),
            label: const Text(
              'Enable Location Services',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => notifier.retry(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Re-check GPS Status'),
          ),
        ],
      );
    }

    // 2. If permission is permanently denied in OS
    if (state.isPermissionPermanentlyDenied) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: () => notifier.openAppSettings(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            icon: const Icon(Icons.app_settings_alt_rounded, size: 20),
            label: const Text(
              'Open App Settings',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => notifier.retry(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry After Granting Permission'),
          ),
        ],
      );
    }

    // 3. If permission not granted yet (denied or not determined)
    if (!state.isPermissionGranted) {
      return ElevatedButton.icon(
        onPressed: state.isBusy ? null : () => notifier.requestPermission(),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        icon: const Icon(Icons.verified_user_rounded, size: 20),
        label: const Text(
          'Grant Location Permission',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      );
    }

    // 4. Permission is granted: option to capture fresh fix and re-verify
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed:
              state.isBusy ? null : () => notifier.captureLocationAndVerify(),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
          icon: state.isLoadingLocation
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Icon(Icons.gps_fixed_rounded, size: 20),
          label: Text(
            state.isLoadingLocation
                ? 'Acquiring GPS Fix...'
                : (state.hasLocation
                    ? 'Re-Acquire Fresh GPS Fix'
                    : 'Acquire Current GPS Fix'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (state.hasLocation && !state.isVerifying) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => notifier.verifyLocation(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryLight,
              side: const BorderSide(color: AppColors.primaryLight),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: const Text(
              'Re-verify Coordinates with API',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}
